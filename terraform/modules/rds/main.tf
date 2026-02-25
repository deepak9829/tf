# ─── RDS PARAMETER GROUP ──────────────────────────────────────────────────────
resource "aws_db_parameter_group" "main" {
  name        = "${var.project_name}-${var.environment}-postgres16-params"
  family      = "postgres16"
  description = "Custom parameter group for ${var.project_name} ${var.environment} PostgreSQL 16"

  # Force SSL connections from all clients
  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-postgres16-params"
    Tier = "Database"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ─── RDS INSTANCE ─────────────────────────────────────────────────────────────
resource "aws_db_instance" "main" {
  identifier = "${var.project_name}-${var.environment}-rds"

  # ── Engine ───────────────────────────────────────────────────────────────────
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  # ── Storage ──────────────────────────────────────────────────────────────────
  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  # ── Database ──────────────────────────────────────────────────────────────────
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password
  port     = 5432

  # ── Network (passed in from root via data blocks) ─────────────────────────────
  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [var.rds_sg_id]
  publicly_accessible    = false

  # ── High Availability ─────────────────────────────────────────────────────────
  multi_az = var.multi_az

  # ── Parameter Group ───────────────────────────────────────────────────────────
  parameter_group_name = aws_db_parameter_group.main.name

  # ── Backups (default settings per ticket) ─────────────────────────────────────
  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"
  copy_tags_to_snapshot   = true

  # ── IAM Auth ──────────────────────────────────────────────────────────────────
  # CKV_AWS_161: allow IAM-based authentication in addition to password auth
  iam_database_authentication_enabled = true

  # ── Logs ──────────────────────────────────────────────────────────────────────
  # CKV_AWS_129: export PostgreSQL and upgrade logs to CloudWatch Logs
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  # ── Monitoring ────────────────────────────────────────────────────────────────
  performance_insights_enabled = var.enable_performance_insights
  monitoring_interval          = 0 # Increase to 60 to enable Enhanced Monitoring

  # ── Lifecycle / Safety ────────────────────────────────────────────────────────
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.project_name}-${var.environment}-rds-final"

  tags = {
    Name = "${var.project_name}-${var.environment}-rds"
    Tier = "Database"
  }
}
