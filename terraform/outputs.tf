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

output "web_sg_id" {
  description = "Web tier Security Group ID"
  value       = module.security.web_sg_id
}

output "app_sg_id" {
  description = "App tier Security Group ID"
  value       = module.security.app_sg_id
}

output "rds_sg_id" {
  description = "RDS Security Group ID"
  value       = module.security.rds_sg_id
}

output "nat_gateway_ids" {
  description = "NAT Gateway IDs"
  value       = module.routing.nat_gateway_ids
}