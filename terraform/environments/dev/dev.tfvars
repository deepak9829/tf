aws_region   = "ap-south-1"
project_name = "three-tier-app"
environment  = "dev"
owner        = "platform-team"
vpc_cidr     = "10.0.0.0/16"

caylent_owner    = "deepak.saini@caylent.com" # Required
caylent_customer = "NA"                       # Optional
caylent_workload = "three-tier-web-app-demo"  # Optional
caylent_project  = "three-tier-web-app-demo"  # Optional

availability_zones = ["ap-south-1a", "ap-south-1b", "ap-south-1c"]

public_subnet_cidrs      = ["10.0.0.0/26", "10.0.1.0/26", "10.0.2.0/26"]
private_app_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
private_db_subnet_cidrs  = ["10.0.20.0/24", "10.0.21.0/24", "10.0.22.0/24"]

admin_ip_cidr     = "14.141.83.114/32" # ← Replace with your IP
enable_nat_per_az = false              # Set true for production HA

tf_state_bucket = "aws-tf-state-bucket-caylent-internal-demo"
tf_state_key    = "dev/terraform.tfstate"
tf_state_region = "ap-south-1"

# ─── RDS ──────────────────────────────────────────────────────────────────────
db_engine_version        = "16.6"
db_instance_class        = "db.t3.micro"
db_allocated_storage     = 20
db_max_allocated_storage = 100
db_name                  = "appdb"
db_username              = "dbadmin"
# db_password is auto-generated and stored in AWS Secrets Manager — not set here

db_multi_az                    = false # Set true for prod HA
db_backup_retention_period     = 7     # AWS default
db_deletion_protection         = false # Set true for prod
db_skip_final_snapshot         = true  # Set false for prod
db_enable_performance_insights = false

# ─── EC2 / ASG (Web + App tiers) ──────────────────────────────────────────────
ec2_instance_type    = "t3.micro"
asg_min_size         = 1
asg_max_size         = 3
asg_desired_capacity = 2

# ─── ROUTE 53 / DNS ───────────────────────────────────────────────────────────
route53_zone_name = "caylent.dev"
app_subdomain     = "web-app"
# Resolves to: web-app.dev.caylent.dev