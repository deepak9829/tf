output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs — Web tier"
  value       = module.subnets.public_subnet_ids
}

output "private_app_subnet_ids" {
  description = "Private subnet IDs — App tier"
  value       = module.subnets.private_app_subnet_ids
}

output "private_db_subnet_ids" {
  description = "Private subnet IDs — DB/RDS tier"
  value       = module.subnets.private_db_subnet_ids
}

output "db_subnet_group_name" {
  description = "RDS DB subnet group name"
  value       = module.subnets.db_subnet_group_name
}

output "nat_gateway_ids" {
  description = "NAT Gateway IDs"
  value       = module.routing.nat_gateway_ids
}

# ─── RDS ──────────────────────────────────────────────────────────────────────
output "rds_endpoint" {
  description = "RDS connection endpoint (host:port)"
  value       = module.rds.rds_endpoint
}

output "rds_address" {
  description = "RDS hostname (without port)"
  value       = module.rds.rds_address
}

output "rds_port" {
  description = "RDS port (5432)"
  value       = module.rds.rds_port
}

output "rds_database_name" {
  description = "Initial database name"
  value       = module.rds.rds_database_name
}

output "rds_arn" {
  description = "RDS instance ARN"
  value       = module.rds.rds_arn
}

output "rds_secret_arn" {
  description = "ARN of the Secrets Manager secret containing RDS credentials"
  value       = module.rds.secret_arn
}

# ─── WEB LAYER ────────────────────────────────────────────────────────────────
output "web_alb_dns_name" {
  description = "Internet-facing Web ALB DNS"
  value       = module.alb_web.alb_dns_name
}

output "web_alb_arn" {
  description = "Web ALB ARN"
  value       = module.alb_web.alb_arn
}

output "web_asg_name" {
  description = "Web tier Auto Scaling Group name"
  value       = module.asg_web.asg_name
}

# ─── APPLICATION LAYER ────────────────────────────────────────────────────────
output "app_alb_dns_name" {
  description = "Internal App ALB DNS"
  value       = module.alb_app.alb_dns_name
}

output "app_alb_arn" {
  description = "App ALB ARN"
  value       = module.alb_app.alb_arn
}

output "app_asg_name" {
  description = "App tier Auto Scaling Group name"
  value       = module.asg_app.asg_name
}

# ─── ACM + DNS ────────────────────────────────────────────────────────────────
output "web_app_url" {
  description = "Public HTTPS URL for the application"
  value       = "https://${var.app_subdomain}.${var.environment}.${var.route53_zone_name}"
}

output "acm_certificate_arn" {
  description = "ARN of the validated ACM certificate"
  value       = aws_acm_certificate_validation.web_app.certificate_arn
}

output "web_app_dns_record" {
  description = "Route 53 FQDN for the web app"
  value       = aws_route53_record.web_app.fqdn
}

# ─── IAM / SSM ────────────────────────────────────────────────────────────────
output "ec2_ssm_role_arn" {
  description = "IAM role ARN attached to EC2 instances"
  value       = module.iam.role_arn
}

output "ec2_ssm_instance_profile_name" {
  description = "IAM instance profile name attached to EC2 instances"
  value       = module.iam.instance_profile_name
}
