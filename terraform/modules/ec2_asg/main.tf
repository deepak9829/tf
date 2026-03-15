# ─── EC2 SECURITY GROUP ───────────────────────────────────────────────────────
resource "aws_security_group" "main" {
  name        = "${var.project_name}-${var.environment}-${var.tier}-sg"
  description = var.tier == "web" ? "Web tier: HTTP/HTTPS public; shell access via SSM only" : "App tier: accepts traffic from App ALB only; shell access via SSM only"
  vpc_id      = var.vpc_id

  # ── Web EC2: ingress from VPC (HTTP) + internet (HTTPS) ──────────────────────
  dynamic "ingress" {
    for_each = var.tier == "web" ? [1] : []
    content {
      # CKV_AWS_260: port 80 restricted to VPC CIDR — HTTPS (443) is the external entry point
      description = "HTTP from VPC only"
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

  # ── App EC2: ingress on port 8000 from App ALB SG only ───────────────────────
  dynamic "ingress" {
    for_each = var.tier == "app" ? [1] : []
    content {
      description     = "App port from App ALB"
      from_port       = 8000
      to_port         = 8000
      protocol        = "tcp"
      security_groups = [var.alb_sg_id]
    }
  }

  # CKV_AWS_382: explicit egress rules instead of catch-all -1
  egress {
    description = "HTTPS outbound - SSM agent, package installs, AWS APIs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  dynamic "egress" {
    for_each = var.tier == "web" ? [1] : []
    content {
      description = "App tier - nginx proxy to App ALB on port 8000"
      from_port   = 8000
      to_port     = 8000
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  dynamic "egress" {
    for_each = var.tier == "app" ? [1] : []
    content {
      description = "PostgreSQL to RDS"
      from_port   = 5432
      to_port     = 5432
      protocol    = "tcp"
      cidr_blocks = [var.vpc_cidr]
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.tier}-sg"
    Tier = var.tier == "web" ? "Web" : "Application"
  }
}

# ─── LATEST AMAZON LINUX 2023 AMI ─────────────────────────────────────────────
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ─── LAUNCH TEMPLATE ──────────────────────────────────────────────────────────
resource "aws_launch_template" "main" {
  name_prefix   = "${var.project_name}-${var.environment}-${var.tier}-lt-"
  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.main.id]

  # CKV_AWS_79: enforce IMDSv2 — disable IMDSv1 to prevent SSRF credential theft
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = var.user_data

  # AL2023 ships with amazon-ssm-agent pre-installed; only the profile is needed for SSM.
  dynamic "iam_instance_profile" {
    for_each = var.iam_instance_profile_name != null ? [1] : []
    content {
      name = var.iam_instance_profile_name
    }
  }

  monitoring {
    enabled = false
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name       = "${var.project_name}-${var.environment}-${var.tier}-ec2"
      Tier       = var.tier == "web" ? "Web" : "Application"
      SSMManaged = "true"
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name = "${var.project_name}-${var.environment}-${var.tier}-vol"
      Tier = var.tier == "web" ? "Web" : "Application"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ─── AUTO SCALING GROUP ────────────────────────────────────────────────────────
resource "aws_autoscaling_group" "main" {
  name                = "${var.project_name}-${var.environment}-${var.tier}-asg"
  vpc_zone_identifier = var.subnet_ids
  target_group_arns   = var.target_group_arns

  health_check_type         = "ELB"
  health_check_grace_period = 300

  min_size         = var.min_size
  max_size         = var.max_size
  desired_capacity = var.desired_capacity

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.environment}-${var.tier}-asg-instance"
    propagate_at_launch = true
  }

  tag {
    key                 = "Tier"
    value               = var.tier == "web" ? "Web" : "Application"
    propagate_at_launch = true
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}
