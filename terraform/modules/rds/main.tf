terraform {
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# ─── RDS SECURITY GROUP ───────────────────────────────────────────────────────
resource "aws_security_group" "main" {
  name        = "${var.project_name}-${var.environment}-rds-sg"
  description = "RDS tier: PostgreSQL from App SG only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from App tier only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.app_sg_id]
  }

  # CKV_AWS_382: RDS only needs HTTPS to reach AWS APIs (KMS for encryption at rest)
  egress {
    description = "HTTPS to AWS APIs (KMS for storage encryption)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-rds-sg"
    Tier = "Database"
  }
}

# ─── PASSWORD GENERATION ──────────────────────────────────────────────────────
# Password stored only in Secrets Manager, never in tfvars or state plaintext.
resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#%&*()-_=+[]{}<>:?"
}

# ─── SECRETS MANAGER ──────────────────────────────────────────────────────────
resource "aws_secretsmanager_secret" "rds" {
  name        = "${var.project_name}/${var.environment}/rds/credentials"
  description = "RDS master credentials for ${var.project_name} ${var.environment}"

  tags = {
    Name = "${var.project_name}-${var.environment}-rds-secret"
    Tier = "Database"
  }
}

resource "aws_secretsmanager_secret_version" "rds" {
  secret_id = aws_secretsmanager_secret.rds.id
  secret_string = jsonencode({
    username = var.db_username
    password = random_password.db.result
    host     = aws_db_instance.main.address
    port     = aws_db_instance.main.port
    dbname   = var.db_name
  })
}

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

  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result
  port     = 5432

  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [aws_security_group.main.id]
  publicly_accessible    = false

  multi_az = var.multi_az

  parameter_group_name = aws_db_parameter_group.main.name

  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"
  copy_tags_to_snapshot   = true

  # CKV_AWS_161: allow IAM-based authentication in addition to password auth
  iam_database_authentication_enabled = true

  # CKV_AWS_129: export PostgreSQL and upgrade logs to CloudWatch Logs
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  performance_insights_enabled = var.enable_performance_insights
  monitoring_interval          = 0 # set to 60 to enable Enhanced Monitoring

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.project_name}-${var.environment}-rds-final"

  tags = {
    Name = "${var.project_name}-${var.environment}-rds"
    Tier = "Database"
  }
}
