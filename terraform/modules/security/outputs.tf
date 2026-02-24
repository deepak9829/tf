# modules/security/outputs.tf
output "web_sg_id"     { value = aws_security_group.web.id }
output "web_alb_sg_id" { value = aws_security_group.web_alb.id }
output "app_alb_sg_id" { value = aws_security_group.app_alb.id }
output "app_sg_id"     { value = aws_security_group.app.id }
output "rds_sg_id"     { value = aws_security_group.rds.id }
