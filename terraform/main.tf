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