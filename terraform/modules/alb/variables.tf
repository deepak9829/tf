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

variable "security_group_ids" {
  description = "Security group IDs to attach to the ALB"
  type        = list(string)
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
  description = "Set true to create an HTTPS:443 listener and redirect HTTP:80 → HTTPS. Must be a static value (not derived from a resource output) because it drives resource count."
  type        = bool
  default     = false
}

variable "certificate_arn" {
  description = "ACM certificate ARN to attach to the HTTPS listener. Required when enable_https = true."
  type        = string
  default     = null
}

variable "access_logs_bucket" {
  description = "S3 bucket name for ALB access logs. When set, access logging is enabled (required for CKV_AWS_91)."
  type        = string
  default     = null
}
