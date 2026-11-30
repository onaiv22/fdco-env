
# ============================================================
# FCDO PLATFORM LAB - APPLICATIONS VPC
# ============================================================
# Private-only VPC for EKS and application workloads.
#
# Internet egress:
# Applications VPC -> Transit Gateway -> Transit VPC
# -> NAT Gateway -> Internet Gateway
#
# CIDR: 10.0.0.0/16
# ============================================================


# ------------------------------------------------------------
# 1. APPLICATIONS VPC
# ------------------------------------------------------------

resource "aws_vpc" "applications" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "fdco-applications-vpc"
    VPC       = "applications"
    Component = "application-platform"
  }
}


# ------------------------------------------------------------
# 2. PRIVATE SUBNET - AZ A
# ------------------------------------------------------------

resource "aws_subnet" "private_a" {
  vpc_id                  = aws_vpc.applications.id
  cidr_block              = "10.0.4.0/22"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = false

  tags = {
    Name                              = "fdco-applications-private-subnet-a"
    VPC                               = "applications"
    Component                         = "application-workloads"
    "kubernetes.io/role/internal-elb" = "1"
  }
}


# ------------------------------------------------------------
# 3. PRIVATE SUBNET - AZ B
# ------------------------------------------------------------

resource "aws_subnet" "private_b" {
  vpc_id                  = aws_vpc.applications.id
  cidr_block              = "10.0.8.0/22"
  availability_zone       = "${var.aws_region}b"
  map_public_ip_on_launch = false

  tags = {
    Name                              = "fdco-applications-private-subnet-b"
    VPC                               = "applications"
    Component                         = "application-workloads"
    "kubernetes.io/role/internal-elb" = "1"
  }
}


# ------------------------------------------------------------
# 4. PRIVATE ROUTE TABLE
# ------------------------------------------------------------

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.applications.id

  tags = {
    Name      = "fdco-applications-private-rt"
    VPC       = "applications"
    Component = "routing"
  }
}


# ------------------------------------------------------------
# 5. DEFAULT ROUTE TO TRANSIT GATEWAY
# ------------------------------------------------------------

resource "aws_route" "eks_default_egress" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.applications
  ]
}


# ------------------------------------------------------------
# 6. PRIVATE SUBNET ROUTE TABLE ASSOCIATIONS
# ------------------------------------------------------------

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private.id
}
