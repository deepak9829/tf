# ─── WEB TIER SECURITY GROUP (Public EC2) ─────────────────────────────────────
resource "aws_security_group" "web" {
  name        = "${var.project_name}-${var.environment}-web-sg"
  description = "Web tier: HTTPS public; shell access via SSM only (no SSH)"
  vpc_id      = var.vpc_id

  ingress {
    # CKV_AWS_260: port 80 restricted to VPC CIDR — HTTPS (443) is the external entry point
    description = "HTTP from VPC only"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # CKV_AWS_382: explicit egress rules instead of catch-all -1
  egress {
    description = "HTTPS outbound - SSM agent, package installs, AWS APIs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "App tier - nginx proxy to App ALB on port 8000"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-web-sg"
    Tier = "Web"
  }
}

# ─── WEB ALB SECURITY GROUP (Internet-facing ALB) ────────────────────────────
resource "aws_security_group" "web_alb" {
  name        = "${var.project_name}-${var.environment}-web-alb-sg"
  description = "Web ALB: HTTP/HTTPS from internet"
  vpc_id      = var.vpc_id

  ingress {
    # CKV_AWS_260: port 80 restricted to VPC CIDR — external clients must use HTTPS (443)
    description = "HTTP from VPC only (internal redirect traffic)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # CKV_AWS_382: explicit egress to web EC2 instances only, not catch-all -1
  egress {
    description = "Forward to Web EC2 instances on port 80"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-web-alb-sg"
    Tier = "Web"
  }
}

# ─── APP ALB SECURITY GROUP (Internal ALB) ───────────────────────────────────
resource "aws_security_group" "app_alb" {
  name        = "${var.project_name}-${var.environment}-app-alb-sg"
  description = "App ALB: port 8000 from Web EC2 tier"
  vpc_id      = var.vpc_id

  ingress {
    description     = "App port from Web EC2 tier"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  # CKV_AWS_382: scope egress to App EC2 instances on port 8000 only
  egress {
    description = "Forward to App EC2 instances on port 8000"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-app-alb-sg"
    Tier = "Application"
  }
}

# ─── APP TIER SECURITY GROUP (Private EC2) ────────────────────────────────────
resource "aws_security_group" "app" {
  name        = "${var.project_name}-${var.environment}-app-sg"
  description = "App tier: accepts traffic from App ALB only; shell access via SSM (no SSH)"
  vpc_id      = var.vpc_id

  ingress {
    description     = "App port from App ALB"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.app_alb.id]
  }

  # CKV_AWS_382: explicit egress rules instead of catch-all -1
  egress {
    description = "HTTPS outbound - SSM agent, package installs, AWS APIs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "PostgreSQL to RDS"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-app-sg"
    Tier = "Application"
  }
}

# ─── RDS SECURITY GROUP (Private DB) ─────────────────────────────────────────
resource "aws_security_group" "rds" {
  name        = "${var.project_name}-${var.environment}-rds-sg"
  description = "RDS tier: PostgreSQL from App SG only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from App tier only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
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

# ─── NETWORK ACLs ─────────────────────────────────────────────────────────────

# Public NACL — Web Tier
resource "aws_network_acl" "public" {
  vpc_id     = var.vpc_id
  subnet_ids = var.public_subnet_ids

  # Inbound: HTTP, HTTPS, SSH from admin, ephemeral ports
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  ingress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.admin_ip_cidr
    from_port  = 22
    to_port    = 22
  }
  # CKV_AWS_231: split ephemeral range into two rules to exclude RDP port 3389
  ingress {
    rule_no    = 130
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 3388
  }
  ingress {
    rule_no    = 131
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 3390
    to_port    = 65535
  }

  # Outbound: all
  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-public-nacl"
    Tier = "Web"
  }
}

# Private NACL — App Tier
resource "aws_network_acl" "app" {
  vpc_id     = var.vpc_id
  subnet_ids = var.private_app_subnet_ids

  # Allow from VPC only
  ingress {
    rule_no    = 90
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 80
    to_port    = 80
  }
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 8000
    to_port    = 8000
  }
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 22
    to_port    = 22
  }
  # CKV_AWS_231: split ephemeral range into two rules to exclude RDP port 3389
  ingress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 3388
  }
  ingress {
    rule_no    = 121
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 3390
    to_port    = 65535
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-app-nacl"
    Tier = "Application"
  }
}

# Private NACL — DB Tier
resource "aws_network_acl" "db" {
  vpc_id     = var.vpc_id
  subnet_ids = var.private_db_subnet_ids

  # PostgreSQL from App subnets only
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 5432
    to_port    = 5432
  }
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 1024
    to_port    = 65535
  }

  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = var.vpc_cidr
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-db-nacl"
    Tier = "Database"
  }
}
