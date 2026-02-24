terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  backend "s3" {}

}


# ─── LOCAL: Build tag map, strip empty optional tags ──────────────────────────
locals {
  # Required tags always present
  required_tags = {
    "caylent:owner" = var.caylent_owner
  }

  # Optional tags — only included if a value is provided
  optional_tags = {
    for k, v in {
      "caylent:customer" = var.caylent_customer
      "caylent:workload" = var.caylent_workload
      "caylent:project"  = var.caylent_project
    } : k => v if v != ""
  }

  # Merge all tags together
  default_tags = merge(
    local.required_tags,
    local.optional_tags,
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  )
}

provider "aws" {
  region = var.aws_region

  # ✅ All resources inherit these tags automatically
  default_tags {
    tags = local.default_tags
  }
}

module "vpc" {
  source       = "./modules/vpc"
  project_name = var.project_name
  environment  = var.environment
  vpc_cidr     = var.vpc_cidr
}

module "subnets" {
  source                   = "./modules/subnets"
  project_name             = var.project_name
  environment              = var.environment
  vpc_id                   = module.vpc.vpc_id
  availability_zones       = var.availability_zones
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
}

module "routing" {
  source                  = "./modules/routing"
  project_name            = var.project_name
  environment             = var.environment
  vpc_id                  = module.vpc.vpc_id
  igw_id                  = module.vpc.igw_id
  public_subnet_ids       = module.subnets.public_subnet_ids
  private_app_subnet_ids  = module.subnets.private_app_subnet_ids
  private_db_subnet_ids   = module.subnets.private_db_subnet_ids
  availability_zones      = var.availability_zones
  enable_nat_per_az       = var.enable_nat_per_az
}

module "security" {
  source                   = "./modules/security"
  project_name             = var.project_name
  environment              = var.environment
  vpc_id                   = module.vpc.vpc_id
  vpc_cidr                 = var.vpc_cidr
  admin_ip_cidr            = var.admin_ip_cidr
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
  public_subnet_ids        = module.subnets.public_subnet_ids
  private_app_subnet_ids   = module.subnets.private_app_subnet_ids
  private_db_subnet_ids    = module.subnets.private_db_subnet_ids
}

# ─── DATA: Look up networking resources provisioned by networking modules ──────
# These data blocks retrieve the DB subnet group and RDS SG by name after
# the networking layer has been applied, decoupling the RDS module from
# direct module output references.

data "aws_db_subnet_group" "main" {
  name = "${var.project_name}-${var.environment}-db-subnet-group"

  depends_on = [module.subnets]
}

data "aws_security_group" "rds" {
  filter {
    name   = "group-name"
    values = ["${var.project_name}-${var.environment}-rds-sg"]
  }

  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }

  depends_on = [module.security]
}

# ─── MODULE: RDS ───────────────────────────────────────────────────────────────
module "rds" {
  source = "./modules/rds"

  project_name = var.project_name
  environment  = var.environment

  # Network config resolved via data blocks above
  db_subnet_group_name = data.aws_db_subnet_group.main.name
  rds_sg_id            = data.aws_security_group.rds.id

  # Engine
  db_engine_version = var.db_engine_version
  db_instance_class = var.db_instance_class

  # Storage
  db_allocated_storage     = var.db_allocated_storage
  db_max_allocated_storage = var.db_max_allocated_storage

  # Database credentials
  db_name     = var.db_name
  db_username = var.db_username
  db_password = var.db_password

  # HA, backups, lifecycle
  multi_az                    = var.db_multi_az
  backup_retention_period     = var.db_backup_retention_period
  deletion_protection         = var.db_deletion_protection
  skip_final_snapshot         = var.db_skip_final_snapshot
  enable_performance_insights = var.db_enable_performance_insights
}

# ─── LOCALS: User-data boot scripts (rendered via templatefile) ───────────────
locals {
  # Web tier: nginx reverse-proxy → App ALB DNS
  web_user_data = base64encode(templatefile("${path.module}/templates/web_userdata.sh.tpl", {
    app_alb_dns = module.alb_app.alb_dns_name
    app_port    = 8000
  }))

  # App tier: Flask + psycopg2 writing to RDS PostgreSQL
  app_user_data = base64encode(templatefile("${path.module}/templates/app_userdata.sh.tpl", {
    db_host = module.rds.rds_address
    db_port = module.rds.rds_port
    db_name = var.db_name
    db_user = var.db_username
    db_pass = var.db_password
  }))
}

# ─── DATA: Look up networking resources for Application and Web layers ─────────
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }
  tags = { Tier = "Web" }

  depends_on = [module.subnets]
}

data "aws_subnets" "private_app" {
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }
  tags = { Tier = "Application" }

  depends_on = [module.subnets]
}

data "aws_security_group" "web_sg" {
  filter {
    name   = "group-name"
    values = ["${var.project_name}-${var.environment}-web-sg"]
  }
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }

  depends_on = [module.security]
}

data "aws_security_group" "web_alb_sg" {
  filter {
    name   = "group-name"
    values = ["${var.project_name}-${var.environment}-web-alb-sg"]
  }
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }

  depends_on = [module.security]
}

data "aws_security_group" "app_sg" {
  filter {
    name   = "group-name"
    values = ["${var.project_name}-${var.environment}-app-sg"]
  }
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }

  depends_on = [module.security]
}

data "aws_security_group" "app_alb_sg" {
  filter {
    name   = "group-name"
    values = ["${var.project_name}-${var.environment}-app-alb-sg"]
  }
  filter {
    name   = "vpc-id"
    values = [module.vpc.vpc_id]
  }

  depends_on = [module.security]
}

# ─── IAM: SSM Session Manager access for EC2 instances ───────────────────────
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
}

# ─── TICKET 5: WEB LAYER ──────────────────────────────────────────────────────

# ─── DATA: Route 53 hosted zone for caylent.dev ───────────────────────────────
data "aws_route53_zone" "caylent_dev" {
  name         = "caylent.dev"
  private_zone = false
}

# ─── ACM: TLS certificate for web-app.caylent.dev ────────────────────────────
resource "aws_acm_certificate" "web_app" {
  domain_name       = "web-app.caylent.dev"
  validation_method = "DNS"

  tags = {
    Name = "${var.project_name}-${var.environment}-web-app-cert"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ─── Route 53: DNS validation records for ACM certificate ────────────────────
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

# ─── ACM: Wait for certificate validation to complete ────────────────────────
resource "aws_acm_certificate_validation" "web_app" {
  certificate_arn         = aws_acm_certificate.web_app.arn
  validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
}

# ─── Route 53: A alias record — web-app.caylent.dev → Web ALB ────────────────
resource "aws_route53_record" "web_app" {
  zone_id = data.aws_route53_zone.caylent_dev.zone_id
  name    = "web-app.caylent.dev"
  type    = "A"

  alias {
    name                   = module.alb_web.alb_dns_name
    zone_id                = module.alb_web.alb_zone_id
    evaluate_target_health = true
  }
}

module "alb_web" {
  source = "./modules/alb"

  project_name       = var.project_name
  environment        = var.environment
  tier               = "web"
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = data.aws_subnets.public.ids
  security_group_ids = [data.aws_security_group.web_alb_sg.id]
  internal           = false
  listener_port      = 80
  target_port        = 80
  health_check_path  = "/health"

  # Static bool — drives resource count, must be known at plan time
  enable_https    = true
  # ARN resolved after apply — safe here because count is controlled by enable_https
  certificate_arn = aws_acm_certificate_validation.web_app.certificate_arn
}

module "asg_web" {
  source = "./modules/ec2_asg"

  project_name      = var.project_name
  environment       = var.environment
  tier              = "web"
  subnet_ids        = data.aws_subnets.public.ids
  security_group_id = data.aws_security_group.web_sg.id
  target_group_arns = [module.alb_web.target_group_arn]
  instance_type     = var.ec2_instance_type
  user_data         = local.web_user_data
  min_size          = var.asg_min_size
  max_size          = var.asg_max_size
  desired_capacity  = var.asg_desired_capacity

  # SSM Session Manager — allows shell access without SSH or bastion
  enable_ssm                = true
  iam_instance_profile_name = module.iam.instance_profile_name

  # Web instances proxy to App ALB — wait for app layer to be ready
  depends_on = [module.alb_app, module.asg_app]
}

# ─── TICKET 4: APPLICATION LAYER ──────────────────────────────────────────────

module "alb_app" {
  source = "./modules/alb"

  project_name       = var.project_name
  environment        = var.environment
  tier               = "app"
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = data.aws_subnets.private_app.ids
  security_group_ids = [data.aws_security_group.app_alb_sg.id]
  internal           = true
  listener_port      = 8000
  target_port        = 8000
  health_check_path  = "/health"
}

module "asg_app" {
  source = "./modules/ec2_asg"

  project_name      = var.project_name
  environment       = var.environment
  tier              = "app"
  subnet_ids        = data.aws_subnets.private_app.ids
  security_group_id = data.aws_security_group.app_sg.id
  target_group_arns = [module.alb_app.target_group_arn]
  instance_type     = var.ec2_instance_type
  user_data         = local.app_user_data
  min_size          = var.asg_min_size
  max_size          = var.asg_max_size
  desired_capacity  = var.asg_desired_capacity

  # SSM Session Manager — allows shell access without SSH or bastion
  enable_ssm                = true
  iam_instance_profile_name = module.iam.instance_profile_name

  # App instances connect to RDS — ensure DB is provisioned first
  depends_on = [module.rds]
}