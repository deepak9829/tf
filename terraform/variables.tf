variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "tf_state_bucket" {
  description = "S3 bucket name for Terraform remote state"
  type        = string
  default     = "aws-tf-state-bucket-caylent-internal-demo"
}

variable "tf_state_key" {
  description = "S3 key path for the state file"
  type        = string
  default     = "dev/terraform.tfstate"
}

variable "tf_state_region" {
  description = "AWS region where the S3 state bucket lives"
  type        = string
  default     = "ap-south-1"
}

# ─── CAYLENT REQUIRED TAGS ────────────────────────────────────────────────────
variable "caylent_owner" {
  description = "Caylent owner email address (required)"
  type        = string
  # e.g. john.doe@caylent.com
}

# ─── CAYLENT OPTIONAL TAGS ────────────────────────────────────────────────────
variable "caylent_customer" {
  description = "Customer name (optional)"
  type        = string
  default     = ""
}

variable "caylent_workload" {
  description = "Customer workload name (optional)"
  type        = string
  default     = ""
}

variable "caylent_project" {
  description = "Internal Caylent project name (optional)"
  type        = string
  default     = ""
}

variable "project_name" {
  description = "Project name for naming and tagging"
  type        = string
  default     = "three-tier-app"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Team or engineer owning this infrastructure"
  type        = string
  default     = "platform-team"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "List of 3 AZs for HA deployment"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# Public /26 subnets - Web tier
variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (Web tier) — /26"
  type        = list(string)
  default     = ["10.0.0.0/26", "10.0.1.0/26", "10.0.2.0/26"]
}

# Private /24 subnets - App tier
variable "private_app_subnet_cidrs" {
  description = "CIDR blocks for private subnets (App tier) — /24"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
}

# Private /24 subnets - DB tier
variable "private_db_subnet_cidrs" {
  description = "CIDR blocks for private subnets (DB/RDS tier) — /24"
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24", "10.0.22.0/24"]
}

variable "admin_ip_cidr" {
  description = "Admin/engineer IP for SSH access — restrict to your IP"
  type        = string
  sensitive   = true
}

variable "enable_nat_per_az" {
  description = "Set true for HA NAT (one per AZ). False = single NAT (cost saving for dev)"
  type        = bool
  default     = false
}