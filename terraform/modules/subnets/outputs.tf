# modules/subnets/outputs.tf
output "public_subnet_ids"      { value = aws_subnet.public[*].id }
output "private_app_subnet_ids" { value = aws_subnet.private_app[*].id }
output "private_db_subnet_ids"  { value = aws_subnet.private_db[*].id }
output "db_subnet_group_name"   { value = aws_db_subnet_group.main.name }