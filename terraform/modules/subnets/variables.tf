# modules/subnets/variables.tf
variable "project_name"             { type = string }
variable "environment"              { type = string }
variable "vpc_id"                   { type = string }
variable "availability_zones"       { type = list(string) }
variable "public_subnet_cidrs"      { type = list(string) }
variable "private_app_subnet_cidrs" { type = list(string) }
variable "private_db_subnet_cidrs"  { type = list(string) }