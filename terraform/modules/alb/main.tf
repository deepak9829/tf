# ─── STATE MIGRATION: listener renamed main → http ────────────────────────────
# Tells Terraform to rename the existing state entry instead of
# destroy-then-create, which would hit a "DuplicateListener" API error.
moved {
  from = aws_lb_listener.main
  to   = aws_lb_listener.http
}

# ─── APPLICATION LOAD BALANCER ────────────────────────────────────────────────
resource "aws_lb" "main" {
  #checkov:skip=CKV_AWS_150: Deletion protection intentionally disabled for non-prod environments.
  name               = "${var.project_name}-${var.environment}-${var.tier}-alb"
  internal           = var.internal
  load_balancer_type = "application"
  security_groups    = var.security_group_ids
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
# enable_https = false → forward directly to target group (app tier / plain HTTP)
# enable_https = true  → 301 redirect to HTTPS:443
#
# var.enable_https is a static bool (not derived from a resource attribute),
# so Terraform can evaluate the dynamic blocks at plan time without error.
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
# Created only when enable_https = true (static bool → count is plan-time known).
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
