aws_region   = "ap-south-1"
project_name = "three-tier-app"
environment  = "prod"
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
enable_nat_per_az = true               # One NAT gateway per AZ for HA

tf_state_bucket = "aws-tf-state-bucket-caylent-internal-demo"
tf_state_key    = "prod/terraform.tfstate"
tf_state_region = "ap-south-1"

# ─── RDS ──────────────────────────────────────────────────────────────────────
db_engine_version        = "16.6"
db_instance_class        = "db.t3.medium"
db_allocated_storage     = 50
db_max_allocated_storage = 500
db_name                  = "appdb"
db_username              = "dbadmin"
# db_password is auto-generated and stored in AWS Secrets Manager — not set here

db_multi_az                    = true  # Multi-AZ for HA
db_backup_retention_period     = 14    # 2-week retention for prod
db_deletion_protection         = true  # Prevent accidental deletion
db_skip_final_snapshot         = false # Always take final snapshot
db_enable_performance_insights = true

# ─── EC2 / ASG (Web + App tiers) ──────────────────────────────────────────────
ec2_instance_type    = "t3.medium"
asg_min_size         = 2
asg_max_size         = 6
asg_desired_capacity = 3

# ─── ROUTE 53 / DNS ───────────────────────────────────────────────────────────
route53_zone_name = "caylent.dev"
app_subdomain     = "web-app"
# Resolves to: web-app.prod.caylent.dev
