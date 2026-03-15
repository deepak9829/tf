variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "rds_secret_arn" {
  description = "ARN of the Secrets Manager secret holding RDS credentials"
  type        = string
}
