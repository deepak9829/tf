output "instance_profile_name" {
  description = "Name of the IAM instance profile to attach to EC2 launch templates"
  value       = aws_iam_instance_profile.ec2_ssm.name
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile"
  value       = aws_iam_instance_profile.ec2_ssm.arn
}

output "role_name" {
  description = "Name of the IAM role"
  value       = aws_iam_role.ec2_ssm.name
}

output "role_arn" {
  description = "ARN of the IAM role"
  value       = aws_iam_role.ec2_ssm.arn
}
