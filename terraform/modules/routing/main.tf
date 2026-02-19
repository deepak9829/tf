# ─── ELASTIC IPs FOR NAT GATEWAYS ─────────────────────────────────────────────
# If enable_nat_per_az = true  → 3 EIPs (one per AZ) for full HA
# If enable_nat_per_az = false → 1 EIP (single NAT, cost-effective for dev)

locals {
  nat_count = var.enable_nat_per_az ? length(var.availability_zones) : 1
}

resource "aws_eip" "nat" {
  count  = local.nat_count
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-${var.environment}-nat-eip-${count.index + 1}"
  }

  depends_on = [var.igw_id]
}

# ─── NAT GATEWAYS ─────────────────────────────────────────────────────────────
resource "aws_nat_gateway" "main" {
  count         = local.nat_count
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = var.public_subnet_ids[count.index]

  tags = {
    Name = "${var.project_name}-${var.environment}-nat-gw-${count.index + 1}"
    AZ   = var.availability_zones[count.index]
  }
}

# ─── PUBLIC ROUTE TABLE ───────────────────────────────────────────────────────
resource "aws_route_table" "public" {
  vpc_id = var.vpc_id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = var.igw_id
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-public-rt"
    Tier = "Web"
  }
}

resource "aws_route_table_association" "public" {
  count          = length(var.public_subnet_ids)
  subnet_id      = var.public_subnet_ids[count.index]
  route_table_id = aws_route_table.public.id
}

# ─── PRIVATE APP ROUTE TABLES (one per AZ for HA) ────────────────────────────
resource "aws_route_table" "private_app" {
  count  = length(var.private_app_subnet_ids)
  vpc_id = var.vpc_id

  route {
    cidr_block     = "0.0.0.0/0"
    # If HA NAT: each AZ uses its own NAT GW. If single NAT: all use NAT GW[0]
    nat_gateway_id = var.enable_nat_per_az ? aws_nat_gateway.main[count.index].id : aws_nat_gateway.main[0].id
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-app-rt-${count.index + 1}"
    Tier = "Application"
    AZ   = var.availability_zones[count.index]
  }
}

resource "aws_route_table_association" "private_app" {
  count          = length(var.private_app_subnet_ids)
  subnet_id      = var.private_app_subnet_ids[count.index]
  route_table_id = aws_route_table.private_app[count.index].id
}

# ─── PRIVATE DB ROUTE TABLES (isolated — no outbound internet) ────────────────
resource "aws_route_table" "private_db" {
  count  = length(var.private_db_subnet_ids)
  vpc_id = var.vpc_id

  # No 0.0.0.0/0 route — DB tier has no internet access
  tags = {
    Name = "${var.project_name}-${var.environment}-db-rt-${count.index + 1}"
    Tier = "Database"
    AZ   = var.availability_zones[count.index]
  }
}

resource "aws_route_table_association" "private_db" {
  count          = length(var.private_db_subnet_ids)
  subnet_id      = var.private_db_subnet_ids[count.index]
  route_table_id = aws_route_table.private_db[count.index].id
}