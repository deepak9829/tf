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
# Grants ssm:UpdateInstanceInformation, ssmmessages:*, ec2messages:* for Session Manager.
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ─── SECRETS MANAGER READ POLICY ──────────────────────────────────────────────
data "aws_iam_policy_document" "secretsmanager_read" {
  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.rds_secret_arn]
  }
}

resource "aws_iam_policy" "secretsmanager_read" {
  name        = "${var.project_name}-${var.environment}-ec2-secretsmanager-read"
  description = "Grants EC2 instances read access to the RDS credentials secret"
  policy      = data.aws_iam_policy_document.secretsmanager_read.json
}

resource "aws_iam_role_policy_attachment" "secretsmanager_read" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = aws_iam_policy.secretsmanager_read.arn
}

# ─── IAM INSTANCE PROFILE ─────────────────────────────────────────────────────
resource "aws_iam_instance_profile" "ec2_ssm" {
  name = "${var.project_name}-${var.environment}-ec2-ssm-profile"
  role = aws_iam_role.ec2_ssm.name

  tags = {
    Name = "${var.project_name}-${var.environment}-ec2-ssm-profile"
  }
}
