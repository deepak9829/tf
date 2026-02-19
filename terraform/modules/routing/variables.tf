# modules/routing/variables.tf
variable "project_name"           { type = string }
variable "environment"            { type = string }
variable "vpc_id"                 { type = string }
variable "igw_id"                 { type = string }
variable "public_subnet_ids"      { type = list(string) }
variable "private_app_subnet_ids" { type = list(string) }
variable "private_db_subnet_ids"  { type = list(string) }
variable "availability_zones"     { type = list(string) }
variable "enable_nat_per_az"      { type = bool }