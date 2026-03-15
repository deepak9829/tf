# modules/subnets/variables.tf
variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC in which to create subnets"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones to deploy subnets into"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public (web-tier) subnets, one per AZ"
  type        = list(string)
}

variable "private_app_subnet_cidrs" {
  description = "CIDR blocks for private app-tier subnets, one per AZ"
  type        = list(string)
}

variable "private_db_subnet_cidrs" {
  description = "CIDR blocks for private database-tier subnets, one per AZ"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR block — used to scope NACL ingress/egress rules"
  type        = string
}

variable "admin_ip_cidr" {
  description = "CIDR block for admin SSH access to public-tier NACL"
  type        = string
}
