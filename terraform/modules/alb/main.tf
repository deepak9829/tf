# ─── STATE MIGRATION: listener renamed main → http ────────────────────────────
# Avoids destroy-then-create, which would hit a "DuplicateListener" API error.
moved {
  from = aws_lb_listener.main
  to   = aws_lb_listener.http
}

# ─── ALB SECURITY GROUP ───────────────────────────────────────────────────────
resource "aws_security_group" "main" {
  name        = "${var.project_name}-${var.environment}-${var.tier}-alb-sg"
  description = var.tier == "web" ? "Web ALB: HTTP/HTTPS from internet" : "App ALB: port 8000 from Web EC2 tier"
  vpc_id      = var.vpc_id

  # ── Web ALB: HTTP from VPC + HTTPS from internet ─────────────────────────────
  dynamic "ingress" {
    for_each = var.tier == "web" ? [1] : []
    content {
      # CKV_AWS_260: port 80 restricted to VPC CIDR — external clients must use HTTPS (443)
      description = "HTTP from VPC only (internal redirect traffic)"
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  dynamic "ingress" {
    for_each = var.tier == "web" ? [1] : []
    content {
      description = "HTTPS from internet"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  # ── App ALB: port 8000 from VPC (Web EC2 instances in private app subnets) ───
  dynamic "ingress" {
    for_each = var.tier == "app" ? [1] : []
    content {
      description = "App port from Web EC2 tier within VPC"
      from_port   = 8000
      to_port     = 8000
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  # CKV_AWS_382: explicit egress to EC2 instances only, not catch-all -1
  dynamic "egress" {
    for_each = var.tier == "web" ? [1] : []
    content {
      description = "Forward to Web EC2 instances on port 80"
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  dynamic "egress" {
    for_each = var.tier == "app" ? [1] : []
    content {
      description = "Forward to App EC2 instances on port 8000"
      from_port   = 8000
      to_port     = 8000
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.tier}-alb-sg"
    Tier = var.tier == "web" ? "Web" : "Application"
  }
}

# ─── APPLICATION LOAD BALANCER ────────────────────────────────────────────────
resource "aws_lb" "main" {
  #checkov:skip=CKV_AWS_150: Deletion protection intentionally disabled for non-prod environments.
  name               = "${var.project_name}-${var.environment}-${var.tier}-alb"
  internal           = var.internal
  load_balancer_type = "application"
  security_groups    = [aws_security_group.main.id]
  subnets            = var.subnet_ids

  enable_deletion_protection = false

  # CKV_AWS_131: drop invalid HTTP header fields to prevent header injection
  drop_invalid_header_fields = true

  # CKV_AWS_91: access logging enabled when bucket is provided
  dynamic "access_logs" {
    for_each = var.access_logs_bucket != null ? [1] : []
    content {
      bucket  = var.access_logs_bucket
      prefix  = "${var.project_name}-${var.environment}-${var.tier}"
      enabled = true
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.tier}-alb"
    Tier = var.tier == "web" ? "Web" : "Application"
  }
}

# ─── TARGET GROUP ─────────────────────────────────────────────────────────────
resource "aws_lb_target_group" "main" {
  name     = "${var.project_name}-${var.environment}-${var.tier}-tg"
  port     = var.target_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    path                = var.health_check_path
    port                = "traffic-port"
    protocol            = "HTTP"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200-299"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.tier}-tg"
    Tier = var.tier == "web" ? "Web" : "Application"
  }
}

# ─── HTTP LISTENER ────────────────────────────────────────────────────────────
# enable_https=false → forward; enable_https=true → 301 redirect to HTTPS:443
resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2: Internal app ALB (enable_https=false) operates over HTTP within the VPC only. TLS terminates at the internet-facing web ALB; adding a private CA for internal-only traffic is out of scope for this workload.
  load_balancer_arn = aws_lb.main.arn
  port              = var.listener_port
  protocol          = "HTTP"

  dynamic "default_action" {
    for_each = var.enable_https ? [1] : []
    content {
      type = "redirect"
      redirect {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  dynamic "default_action" {
    for_each = var.enable_https ? [] : [1]
    content {
      type             = "forward"
      target_group_arn = aws_lb_target_group.main.arn
    }
  }
}

# ─── HTTPS LISTENER ───────────────────────────────────────────────────────────
resource "aws_lb_listener" "https" {
  count = var.enable_https ? 1 : 0

  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}
