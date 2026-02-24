variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

# ─── NETWORK (resolved via data blocks in root) ───────────────────────────────
variable "db_subnet_group_name" {
  description = "Name of the DB subnet group (looked up via data block in root)"
  type        = string
}

variable "rds_sg_id" {
  description = "Security group ID for RDS (looked up via data block in root)"
  type        = string
}

# ─── ENGINE ───────────────────────────────────────────────────────────────────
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

# ─── STORAGE ──────────────────────────────────────────────────────────────────
variable "db_allocated_storage" {
  description = "Initial allocated storage in GB"
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Max storage for autoscaling in GB (0 = disabled)"
  type        = number
  default     = 100
}

# ─── DATABASE ─────────────────────────────────────────────────────────────────
variable "db_name" {
  description = "Name of the initial database to create"
  type        = string
}

variable "db_username" {
  description = "Master username for the RDS instance"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Master password for the RDS instance"
  type        = string
  sensitive   = true
}

# ─── HIGH AVAILABILITY ────────────────────────────────────────────────────────
variable "multi_az" {
  description = "Enable Multi-AZ deployment for HA (recommended for prod)"
  type        = bool
  default     = false
}

# ─── BACKUPS ──────────────────────────────────────────────────────────────────
variable "backup_retention_period" {
  description = "Days to retain automated backups (1-35; 0 disables backups)"
  type        = number
  default     = 7
}

# ─── LIFECYCLE / SAFETY ───────────────────────────────────────────────────────
variable "deletion_protection" {
  description = "Prevent accidental deletion of the RDS instance"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip final snapshot on destroy (set false for prod)"
  type        = bool
  default     = true
}

# ─── MONITORING ───────────────────────────────────────────────────────────────
variable "enable_performance_insights" {
  description = "Enable RDS Performance Insights"
  type        = bool
  default     = false
}
