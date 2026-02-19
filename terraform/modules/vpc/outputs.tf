# modules/vpc/outputs.tf
output "vpc_id" { value = aws_vpc.main.id }
output "igw_id" { value = aws_internet_gateway.main.id }