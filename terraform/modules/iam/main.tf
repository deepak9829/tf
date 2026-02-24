# ─── EC2 TRUST POLICY ─────────────────────────────────────────────────────────
data "aws_iam_policy_document" "ec2_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# ─── IAM ROLE ─────────────────────────────────────────────────────────────────
resource "aws_iam_role" "ec2_ssm" {
  name               = "${var.project_name}-${var.environment}-ec2-ssm-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
  description        = "Allows EC2 instances to register with SSM Session Manager"

  tags = {
    Name = "${var.project_name}-${var.environment}-ec2-ssm-role"
  }
}

# ─── SSM MANAGED POLICY ATTACHMENT ────────────────────────────────────────────
# AmazonSSMManagedInstanceCore grants:
#   ssm:UpdateInstanceInformation, ssmmessages:*, ec2messages:*
# Required for Session Manager shell access (no SSH or bastion needed).
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ─── IAM INSTANCE PROFILE ─────────────────────────────────────────────────────
# Wraps the IAM role so it can be attached to EC2 launch templates.
resource "aws_iam_instance_profile" "ec2_ssm" {
  name = "${var.project_name}-${var.environment}-ec2-ssm-profile"
  role = aws_iam_role.ec2_ssm.name

  tags = {
    Name = "${var.project_name}-${var.environment}-ec2-ssm-profile"
  }
}
