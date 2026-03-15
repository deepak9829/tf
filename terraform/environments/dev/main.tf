terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
  backend "s3" {}

}


# ─── LOCAL: Build tag map, strip empty optional tags ──────────────────────────
locals {
  required_tags = {
    "caylent:owner" = var.caylent_owner
  }

  # Omit optional tags when value is empty string
  optional_tags = {
    for k, v in {
      "caylent:customer" = var.caylent_customer
      "caylent:workload" = var.caylent_workload
      "caylent:project"  = var.caylent_project
    } : k => v if v != ""
  }

  default_tags = merge(
    local.required_tags,
    local.optional_tags,
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  )

  # Use a local (plan-time known string) rather than aws_s3_bucket.alb_logs.id
  # which is "known after apply", causing CKV_AWS_91 to see access_logs = [] in plan.
  alb_logs_bucket_name = "${var.project_name}-${var.environment}-alb-logs-${data.aws_caller_identity.current.account_id}"
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.default_tags
  }
}

module "vpc" {
  source       = "../../modules/vpc"
  project_name = var.project_name
  environment  = var.environment
  vpc_cidr     = var.vpc_cidr
}

module "subnets" {
  source                   = "../../modules/subnets"
  project_name             = var.project_name
  environment              = var.environment
  vpc_id                   = module.vpc.vpc_id
  availability_zones       = var.availability_zones
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
  vpc_cidr                 = var.vpc_cidr
  admin_ip_cidr            = var.admin_ip_cidr
}

module "routing" {
  source                 = "../../modules/routing"
  project_name           = var.project_name
  environment            = var.environment
  vpc_id                 = module.vpc.vpc_id
  igw_id                 = module.vpc.igw_id
  public_subnet_ids      = module.subnets.public_subnet_ids
  private_app_subnet_ids = module.subnets.private_app_subnet_ids
  private_db_subnet_ids  = module.subnets.private_db_subnet_ids
  availability_zones     = var.availability_zones
  enable_nat_per_az      = var.enable_nat_per_az
}

module "rds" {
  source = "../../modules/rds"

  project_name = var.project_name
  environment  = var.environment

  vpc_id               = module.vpc.vpc_id
  vpc_cidr             = var.vpc_cidr
  db_subnet_group_name = module.subnets.db_subnet_group_name
  app_sg_id            = module.asg_app.sg_id

  db_engine_version = var.db_engine_version
  db_instance_class = var.db_instance_class

  db_allocated_storage     = var.db_allocated_storage
  db_max_allocated_storage = var.db_max_allocated_storage

  db_name     = var.db_name
  db_username = var.db_username

  multi_az                    = var.db_multi_az
  backup_retention_period     = var.db_backup_retention_period
  deletion_protection         = var.db_deletion_protection
  skip_final_snapshot         = var.db_skip_final_snapshot
  enable_performance_insights = var.db_enable_performance_insights
}

# ─── LOCALS: User-data boot scripts (rendered via templatefile) ───────────────
locals {
  web_user_data = base64encode(templatefile("${path.module}/../../templates/web_userdata.sh.tpl", {
    app_alb_dns = module.alb_app.alb_dns_name
    app_port    = 8000
  }))

  app_user_data = base64encode(templatefile("${path.module}/../../templates/app_userdata.sh.tpl", {
    db_host    = module.rds.rds_address
    db_port    = module.rds.rds_port
    db_name    = var.db_name
    secret_arn = module.rds.secret_arn
    aws_region = var.aws_region
  }))
}

# ─── ALB ACCESS LOGS: S3 bucket ───────────────────────────────────────────────
# Bucket name includes account ID for global uniqueness (CKV_AWS_91).

data "aws_caller_identity" "current" {}

data "aws_elb_service_account" "main" {}

resource "aws_s3_bucket" "alb_logs" {
  bucket        = local.alb_logs_bucket_name
  force_destroy = true

  tags = {
    Name = "${var.project_name}-${var.environment}-alb-logs"
  }
}

resource "aws_s3_bucket_public_access_block" "alb_logs" {
  bucket                  = aws_s3_bucket.alb_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id

  rule {
    id     = "expire-alb-logs"
    status = "Enabled"

    filter {}

    expiration {
      days = 90
    }
  }
}

# ap-south-1 and pre-2022 regions use the ELB service account principal, not delivery.logs.amazonaws.com
resource "aws_s3_bucket_policy" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ELBAccessLogDelivery"
        Effect = "Allow"
        Principal = {
          AWS = data.aws_elb_service_account.main.arn
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.alb_logs.arn}/*"
      }
    ]
  })
}

# ─── IAM: SSM Session Manager access for EC2 instances ───────────────────────
module "iam" {
  source = "../../modules/iam"

  project_name   = var.project_name
  environment    = var.environment
  rds_secret_arn = module.rds.secret_arn
}

# ─── WEB LAYER ────────────────────────────────────────────────────────────────

data "aws_route53_zone" "caylent_dev" {
  name         = var.route53_zone_name
  private_zone = false
}

resource "aws_acm_certificate" "web_app" {
  domain_name       = "${var.app_subdomain}.${var.environment}.${var.route53_zone_name}"
  validation_method = "DNS"

  tags = {
    Name = "${var.project_name}-${var.environment}-web-app-cert"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.web_app.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  zone_id         = data.aws_route53_zone.caylent_dev.zone_id
  name            = each.value.name
  type            = each.value.type
  ttl             = 60
  records         = [each.value.record]
}

resource "aws_acm_certificate_validation" "web_app" {
  certificate_arn         = aws_acm_certificate.web_app.arn
  validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
}

resource "aws_route53_record" "web_app" {
  zone_id = data.aws_route53_zone.caylent_dev.zone_id
  name    = "${var.app_subdomain}.${var.environment}.${var.route53_zone_name}"
  type    = "A"

  alias {
    name                   = module.alb_web.alb_dns_name
    zone_id                = module.alb_web.alb_zone_id
    evaluate_target_health = true
  }
}

module "alb_web" {
  source = "../../modules/alb"

  project_name      = var.project_name
  environment       = var.environment
  tier              = "web"
  vpc_id            = module.vpc.vpc_id
  vpc_cidr          = var.vpc_cidr
  subnet_ids        = module.subnets.public_subnet_ids
  internal          = false
  listener_port     = 80
  target_port       = 80
  health_check_path = "/health"

  enable_https    = true
  certificate_arn = aws_acm_certificate_validation.web_app.certificate_arn

  access_logs_bucket = local.alb_logs_bucket_name
}

module "asg_web" {
  source = "../../modules/ec2_asg"

  project_name              = var.project_name
  environment               = var.environment
  tier                      = "web"
  vpc_id                    = module.vpc.vpc_id
  vpc_cidr                  = var.vpc_cidr
  subnet_ids                = module.subnets.private_app_subnet_ids
  target_group_arns         = [module.alb_web.target_group_arn]
  instance_type             = var.ec2_instance_type
  user_data                 = local.web_user_data
  min_size                  = var.asg_min_size
  max_size                  = var.asg_max_size
  desired_capacity          = var.asg_desired_capacity
  iam_instance_profile_name = module.iam.instance_profile_name
}

# ─── APPLICATION LAYER ────────────────────────────────────────────────────────

module "alb_app" {
  source = "../../modules/alb"

  project_name      = var.project_name
  environment       = var.environment
  tier              = "app"
  vpc_id            = module.vpc.vpc_id
  vpc_cidr          = var.vpc_cidr
  subnet_ids        = module.subnets.private_app_subnet_ids
  internal          = true
  listener_port     = 8000
  target_port       = 8000
  health_check_path = "/health"

  access_logs_bucket = local.alb_logs_bucket_name
}

module "asg_app" {
  source = "../../modules/ec2_asg"

  project_name              = var.project_name
  environment               = var.environment
  tier                      = "app"
  vpc_id                    = module.vpc.vpc_id
  vpc_cidr                  = var.vpc_cidr
  subnet_ids                = module.subnets.private_app_subnet_ids
  alb_sg_id                 = module.alb_app.sg_id
  target_group_arns         = [module.alb_app.target_group_arn]
  instance_type             = var.ec2_instance_type
  user_data                 = local.app_user_data
  min_size                  = var.asg_min_size
  max_size                  = var.asg_max_size
  desired_capacity          = var.asg_desired_capacity
  iam_instance_profile_name = module.iam.instance_profile_name
}