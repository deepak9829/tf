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
variable "subnet_ids" {
  description = "Subnet IDs for the ASG (public for web, private for app)"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group ID to attach to EC2 instances"
  type        = string
}

variable "target_group_arns" {
  description = "List of ALB target group ARNs to register instances with"
  type        = list(string)
  default     = []
}

# ─── INSTANCE ─────────────────────────────────────────────────────────────────
variable "instance_type" {
  description = "EC2 instance type (t3.micro per ticket requirement)"
  type        = string
  default     = "t3.micro"
}

variable "user_data" {
  description = "Base64-encoded user data script to run on instance launch"
  type        = string
  default     = null
}

# ─── IAM / SSM ────────────────────────────────────────────────────────────────
variable "enable_ssm" {
  description = "Set true to attach an IAM instance profile enabling SSM Session Manager shell access (no SSH required). Must be a static value — it drives the iam_instance_profile dynamic block."
  type        = bool
  default     = false
}

variable "iam_instance_profile_name" {
  description = "Name of the IAM instance profile to attach. Required when enable_ssm = true."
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
