
# ============================================================
# FCDO PLATFORM LAB - OPERATIONS VPC
# ============================================================
# Purpose:
# Private operational services including future:
# - Amazon WorkSpaces
# - AD Connector
# - Operational applications
#
# CIDR: 10.20.0.0/16
# Egress: Transit Gateway -> Transit VPC -> NAT Gateway
# ============================================================


# ------------------------------------------------------------
# 1. OPERATIONS VPC
# ------------------------------------------------------------

resource "aws_vpc" "operations" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "fdco-operations-vpc"
    VPC       = "operations"
    Component = "operations-platform"
  }
}


# ------------------------------------------------------------
# 2. PRIVATE SUBNET - AZ A
# ------------------------------------------------------------

resource "aws_subnet" "operations_private_a" {
  vpc_id                  = aws_vpc.operations.id
  cidr_block              = "10.20.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = false

  tags = {
    Name      = "fdco-operations-private-subnet-a"
    VPC       = "operations"
    Component = "operations-workloads"
  }
}


# ------------------------------------------------------------
# 3. PRIVATE SUBNET - AZ B
# ------------------------------------------------------------

resource "aws_subnet" "operations_private_b" {
  vpc_id                  = aws_vpc.operations.id
  cidr_block              = "10.20.2.0/24"
  availability_zone       = "${var.aws_region}b"
  map_public_ip_on_launch = false

  tags = {
    Name      = "fdco-operations-private-subnet-b"
    VPC       = "operations"
    Component = "operations-workloads"
  }
}


# ------------------------------------------------------------
# 4. PRIVATE ROUTE TABLE - AZ A&B
# ------------------------------------------------------------

resource "aws_route_table" "operations_private" {
  vpc_id = aws_vpc.operations.id

  tags = {
    Name      = "fdco-operations-private-rt-a"
    VPC       = "operations"
    Component = "routing"
  }
}

# ------------------------------------------------------------
# 5. DEFAULT ROUTE TO TRANSIT GATEWAY
# ------------------------------------------------------------

resource "aws_route" "operations_default_egress" {
  route_table_id         = aws_route_table.operations_private.id
  destination_cidr_block = "0.0.0.0/0"
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.operations
  ]
}
# ------------------------------------------------------------
# 6. PRIVATE SUBNET ROUTE TABLE ASSOCIATIONS
# ------------------------------------------------------------

resource "aws_route_table_association" "operations_private_a" {
  subnet_id      = aws_subnet.operations_private_a.id
  route_table_id = aws_route_table.operations_private.id
}

resource "aws_route_table_association" "operations_private_b" {
  subnet_id      = aws_subnet.operations_private_b.id
  route_table_id = aws_route_table.operations_private.id
}
