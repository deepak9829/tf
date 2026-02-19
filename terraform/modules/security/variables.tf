# modules/security/variables.tf
variable "project_name"             { type = string }
variable "environment"              { type = string }
variable "vpc_id"                   { type = string }
variable "vpc_cidr"                 { type = string }
variable "admin_ip_cidr"            { type = string }
variable "public_subnet_cidrs"      { type = list(string) }
variable "private_app_subnet_cidrs" { type = list(string) }
variable "private_db_subnet_cidrs"  { type = list(string) }
variable "public_subnet_ids"        { type = list(string) }
variable "private_app_subnet_ids"   { type = list(string) }
variable "private_db_subnet_ids"    { type = list(string) }