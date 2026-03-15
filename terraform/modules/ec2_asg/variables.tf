variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "tier" {
  description = "Tier label: 'web' for public tier, 'app' for private tier"
  type        = string
  validation {
    condition     = contains(["web", "app"], var.tier)
    error_message = "tier must be 'web' or 'app'."
  }
}

# ─── NETWORK ──────────────────────────────────────────────────────────────────
variable "vpc_id" {
  description = "VPC ID for the EC2 security group"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block — used to scope security group ingress/egress rules"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for the ASG (public for web, private for app)"
  type        = list(string)
}

variable "alb_sg_id" {
  description = "ALB security group ID for SG-based ingress rules (app tier). Null for web tier (uses CIDR rules)."
  type        = string
  default     = null
}

variable "target_group_arns" {
  description = "List of ALB target group ARNs to register instances with"
  type        = list(string)
  default     = []
}

# ─── INSTANCE ─────────────────────────────────────────────────────────────────
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "user_data" {
  description = "Base64-encoded user data script to run on instance launch"
  type        = string
  default     = null
}

# ─── IAM / SSM ────────────────────────────────────────────────────────────────
variable "iam_instance_profile_name" {
  description = "IAM instance profile to attach for SSM access"
  type        = string
  default     = null
}

# ─── SCALING ──────────────────────────────────────────────────────────────────
variable "min_size" {
  description = "Minimum number of instances in the ASG"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of instances in the ASG"
  type        = number
  default     = 3
}

variable "desired_capacity" {
  description = "Desired number of running instances"
  type        = number
  default     = 2
}
