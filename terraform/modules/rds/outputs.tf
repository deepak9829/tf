output "rds_endpoint" {
  description = "RDS connection endpoint (host:port)"
  value       = aws_db_instance.main.endpoint
}

output "rds_address" {
  description = "RDS hostname (without port) — use in app connection strings"
  value       = aws_db_instance.main.address
}

output "rds_port" {
  description = "RDS port (5432 for PostgreSQL)"
  value       = aws_db_instance.main.port
}

output "rds_database_name" {
  description = "Name of the initial database"
  value       = aws_db_instance.main.db_name
}

output "rds_username" {
  description = "RDS master username"
  value       = aws_db_instance.main.username
  sensitive   = true
}

output "rds_arn" {
  description = "RDS instance ARN"
  value       = aws_db_instance.main.arn
}

output "rds_id" {
  description = "RDS instance identifier"
  value       = aws_db_instance.main.id
}
