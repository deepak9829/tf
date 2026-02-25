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

  vpc_security_group_ids = [var.security_group_id]

  # CKV_AWS_79: enforce IMDSv2 — disable IMDSv1 to prevent SSRF credential theft
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # User data runs on first boot (base64-encoded script passed from root)
  user_data = var.user_data

  # IAM instance profile — attach when provided (grants SSM Session Manager access).
  # AL2023 ships with amazon-ssm-agent pre-installed; no user-data changes needed.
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

  # Use ELB health checks so ALB controls instance lifecycle
  health_check_type         = "ELB"
  health_check_grace_period = 300

  min_size         = var.min_size
  max_size         = var.max_size
  desired_capacity = var.desired_capacity

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  # Propagate Name tag to instances launched by the ASG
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
