# modules/routing/outputs.tf
output "nat_gateway_ids" { value = aws_nat_gateway.main[*].id }
output "public_route_table_id" { value = aws_route_table.public.id }
output "private_app_route_table_ids" { value = aws_route_table.private_app[*].id }
output "private_db_route_table_ids" { value = aws_route_table.private_db[*].id }