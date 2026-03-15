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

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (Web tier) — /26"
  type        = list(string)
  default     = ["10.0.0.0/26", "10.0.1.0/26", "10.0.2.0/26"]
}

variable "private_app_subnet_cidrs" {
  description = "CIDR blocks for private subnets (App tier) — /24"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
}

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

# ─── RDS ──────────────────────────────────────────────────────────────────────
variable "db_engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "16.3"
}

variable "db_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "Initial allocated storage in GB"
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Max storage for autoscaling in GB"
  type        = number
  default     = 100
}

variable "db_name" {
  description = "Name of the initial database to create"
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Master username for the RDS instance"
  type        = string
  sensitive   = true
}

variable "db_multi_az" {
  description = "Enable Multi-AZ for HA (false for dev, true for prod)"
  type        = bool
  default     = false
}

variable "db_backup_retention_period" {
  description = "Days to retain automated backups"
  type        = number
  default     = 7
}

variable "db_deletion_protection" {
  description = "Prevent accidental RDS deletion (enable for prod)"
  type        = bool
  default     = false
}

variable "db_skip_final_snapshot" {
  description = "Skip final snapshot on destroy (true for dev, false for prod)"
  type        = bool
  default     = true
}

variable "db_enable_performance_insights" {
  description = "Enable RDS Performance Insights"
  type        = bool
  default     = false
}

# ─── EC2 / ASG (Web + App tiers) ──────────────────────────────────────────────
variable "ec2_instance_type" {
  description = "EC2 instance type for web and app tier ASGs"
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimum number of EC2 instances in each ASG"
  type        = number
  default     = 1
}

variable "asg_max_size" {
  description = "Maximum number of EC2 instances in each ASG"
  type        = number
  default     = 3
}

variable "asg_desired_capacity" {
  description = "Desired number of running EC2 instances in each ASG"
  type        = number
  default     = 2
}

# ─── ROUTE 53 / DNS ───────────────────────────────────────────────────────────
variable "route53_zone_name" {
  description = "Route 53 hosted zone domain name (e.g. caylent.dev)"
  type        = string
  default     = "caylent.dev"
}

variable "app_subdomain" {
  description = "Subdomain prefix for the web application record (e.g. web-app)"
  type        = string
  default     = "web-app"
}