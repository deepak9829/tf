# ─── PUBLIC SUBNETS — Web Tier (/26) ─────────────────────────────────────────
resource "aws_subnet" "public" {
  count                   = length(var.public_subnet_cidrs)
  vpc_id                  = var.vpc_id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-${var.environment}-public-subnet-${count.index + 1}"
    Tier = "Web"
    AZ   = var.availability_zones[count.index]
    Type = "Public"
  }
}

# ─── PRIVATE SUBNETS — App Tier (/24) ─────────────────────────────────────────
resource "aws_subnet" "private_app" {
  count             = length(var.private_app_subnet_cidrs)
  vpc_id            = var.vpc_id
  cidr_block        = var.private_app_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.project_name}-${var.environment}-app-subnet-${count.index + 1}"
    Tier = "Application"
    AZ   = var.availability_zones[count.index]
    Type = "Private"
  }
}

# ─── PRIVATE SUBNETS — DB Tier (/24) ──────────────────────────────────────────
resource "aws_subnet" "private_db" {
  count             = length(var.private_db_subnet_cidrs)
  vpc_id            = var.vpc_id
  cidr_block        = var.private_db_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.project_name}-${var.environment}-db-subnet-${count.index + 1}"
    Tier = "Database"
    AZ   = var.availability_zones[count.index]
    Type = "Private"
  }
}

# ─── RDS SUBNET GROUP ─────────────────────────────────────────────────────────
resource "aws_db_subnet_group" "main" {
  name        = "${var.project_name}-${var.environment}-db-subnet-group"
  description = "RDS subnet group across all AZs"
  subnet_ids  = aws_subnet.private_db[*].id

  tags = {
    Name = "${var.project_name}-${var.environment}-db-subnet-group"
    Tier = "Database"
  }
}