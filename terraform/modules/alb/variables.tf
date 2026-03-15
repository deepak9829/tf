variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "tier" {
  description = "Tier label: 'web' for internet-facing, 'app' for internal"
  type        = string
  validation {
    condition     = contains(["web", "app"], var.tier)
    error_message = "tier must be 'web' or 'app'."
  }
}

variable "vpc_id" {
  description = "VPC ID for the target group"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets to attach the ALB to (public for web, private for app)"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR block — used to scope security group rules"
  type        = string
}


variable "internal" {
  description = "true = internal ALB (app tier), false = internet-facing (web tier)"
  type        = bool
  default     = false
}

variable "listener_port" {
  description = "Port the ALB listener will accept traffic on"
  type        = number
  default     = 80
}

variable "target_port" {
  description = "Port on EC2 instances that the ALB forwards traffic to"
  type        = number
  default     = 80
}

variable "health_check_path" {
  description = "HTTP path for ALB health checks"
  type        = string
  default     = "/"
}

variable "enable_https" {
  description = "Create HTTPS:443 listener and redirect HTTP → HTTPS. Must be a static value (drives resource count)."
  type        = bool
  default     = false
}

variable "certificate_arn" {
  description = "ACM certificate ARN for the HTTPS listener. Required when enable_https = true."
  type        = string
  default     = null
}

variable "access_logs_bucket" {
  description = "S3 bucket name for ALB access logs. Omit to disable logging."
  type        = string
  default     = null
}
