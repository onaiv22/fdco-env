
# ============================================================
# FCDO PLATFORM LAB - TRANSIT VPC
# ============================================================
# Purpose:
# Centralised networking for the FCDO platform lab.
#
# Provides:
# - Transit VPC
# - Internet Gateway
# - Public subnet for NAT Gateway
# - Private subnet for Transit Gateway attachment
# - Public and private route tables
# - NAT Gateway for centralised outbound internet access
#
# CIDR: 10.100.0.0/16
# Region: eu-west-2
#
# Future:
# - AWS Client VPN
# - Additional subnets for high availability
# ============================================================


# ------------------------------------------------------------
# 1. TRANSIT VPC
# ------------------------------------------------------------

resource "aws_vpc" "transit" {
  cidr_block           = "10.100.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "fdco-transit-vpc"
    VPC       = "transit"
    Component = "networking"
  }
}


# ------------------------------------------------------------
# 2. INTERNET GATEWAY
# ------------------------------------------------------------

resource "aws_internet_gateway" "transit" {
  vpc_id = aws_vpc.transit.id

  tags = {
    Name      = "fdco-transit-internet-gateway"
    VPC       = "transit"
    Component = "egress"
  }
}


# ------------------------------------------------------------
# 3. PUBLIC SUBNET - NAT GATEWAY
# ------------------------------------------------------------

resource "aws_subnet" "transit_public_a" {
  vpc_id                  = aws_vpc.transit.id
  cidr_block              = "10.100.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = false

  tags = {
    Name      = "fdco-transit-public-subnet-a"
    VPC       = "transit"
    Component = "egress"
  }
}


# ------------------------------------------------------------
# 4. PRIVATE SUBNET - TRANSIT GATEWAY ATTACHMENT
# ------------------------------------------------------------

resource "aws_subnet" "transit_tgw_a" {
  vpc_id                  = aws_vpc.transit.id
  cidr_block              = "10.100.10.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = false

  tags = {
    Name      = "fdco-transit-tgw-subnet-a"
    VPC       = "transit"
    Component = "networking"
  }
}


# ------------------------------------------------------------
# 5. PUBLIC ROUTE TABLE
# ------------------------------------------------------------
# Routes outbound internet traffic to the Internet Gateway.

resource "aws_route_table" "transit_public" {
  vpc_id = aws_vpc.transit.id

  tags = {
    Name      = "fdco-transit-public-rt"
    VPC       = "transit"
    Component = "routing"
  }
}

resource "aws_route" "transit_public_internet" {
  route_table_id         = aws_route_table.transit_public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.transit.id
}

resource "aws_route_table_association" "transit_public_a" {
  subnet_id      = aws_subnet.transit_public_a.id
  route_table_id = aws_route_table.transit_public.id
}


# ------------------------------------------------------------
# 6. TGW ATTACHMENT SUBNET ROUTE TABLE
# ------------------------------------------------------------
# Sends outbound traffic received from the Transit Gateway
# towards the NAT Gateway.

resource "aws_route_table" "transit_tgw" {
  vpc_id = aws_vpc.transit.id

  tags = {
    Name      = "fdco-transit-tgw-rt"
    VPC       = "transit"
    Component = "routing"
  }
}

resource "aws_route_table_association" "transit_tgw_a" {
  subnet_id      = aws_subnet.transit_tgw_a.id
  route_table_id = aws_route_table.transit_tgw.id
}


# ------------------------------------------------------------
# 7. ELASTIC IP FOR NAT GATEWAY
# ------------------------------------------------------------

resource "aws_eip" "transit_nat" {
  domain = "vpc"

  tags = {
    Name      = "fdco-transit-nat-eip-a"
    VPC       = "transit"
    Component = "egress"
  }
}


# ------------------------------------------------------------
# 8. NAT GATEWAY
# ------------------------------------------------------------
# Provides outbound internet connectivity for private
# workloads routed through the Transit VPC.

resource "aws_nat_gateway" "transit" {
  allocation_id = aws_eip.transit_nat.id
  subnet_id     = aws_subnet.transit_public_a.id

  depends_on = [aws_internet_gateway.transit]

  tags = {
    Name      = "fdco-transit-nat-gateway-a"
    VPC       = "transit"
    Component = "egress"
  }
}


# ------------------------------------------------------------
# 9. DEFAULT ROUTE FROM TGW SUBNET TO NAT GATEWAY
# ------------------------------------------------------------

resource "aws_route" "transit_tgw_to_nat" {
  route_table_id         = aws_route_table.transit_tgw.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.transit.id
}
