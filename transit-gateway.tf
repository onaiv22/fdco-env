
# ============================================================
# FCDO PLATFORM LAB - TRANSIT GATEWAY
# ============================================================
# Purpose:
# Central connectivity between FCDO platform VPCs.
#
# Current attachments:
# - Transit VPC
# - Applications VPC
# - Operations VPC
#
# Future attachments:
# - CI VPC
#
# Centralised outbound traffic:
# Applications VPC -> TGW -> Transit VPC -> NAT -> Internet
# ============================================================


# ------------------------------------------------------------
# 1. CENTRAL TRANSIT GATEWAY
# ------------------------------------------------------------

resource "aws_ec2_transit_gateway" "main" {
  description                     = "Central Transit Gateway for FCDO Platform Lab"
  default_route_table_association = "enable"
  default_route_table_propagation = "enable"
  dns_support                     = "enable"

  tags = {
    Name      = "fdco-central-transit-gateway"
    Component = "networking"
  }
}


# ------------------------------------------------------------
# 2. TRANSIT VPC ATTACHMENT
# ------------------------------------------------------------

resource "aws_ec2_transit_gateway_vpc_attachment" "transit" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = aws_vpc.transit.id

  subnet_ids = [
    aws_subnet.transit_tgw_a.id
  ]

  tags = {
    Name      = "fdco-transit-vpc-tgw-attachment"
    VPC       = "transit"
    Component = "networking"
  }
}


# ------------------------------------------------------------
# 3. APPLICATIONS VPC ATTACHMENT
# ------------------------------------------------------------

resource "aws_ec2_transit_gateway_vpc_attachment" "applications" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = aws_vpc.applications.id

  subnet_ids = [
    aws_subnet.private_a.id,
    aws_subnet.private_b.id
  ]

  tags = {
    Name      = "fdco-applications-vpc-tgw-attachment"
    VPC       = "applications"
    Component = "networking"
  }
}

# ------------------------------------------------------------
# 6. OPERATION VPC ATTACHMENT
# ------------------------------------------------------------

resource "aws_ec2_transit_gateway_vpc_attachment" "operations" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = aws_vpc.operations.id

  subnet_ids = [
    aws_subnet.operations_private_a.id,
    aws_subnet.operations_private_b.id
  ]

  tags = {
    Name      = "fdco-operations-vpc-tgw-attachment"
    VPC       = "operations"
    Component = "networking"
  }
}

# ------------------------------------------------------------
# Transit public subnet -> Operations VPC
# Required for return traffic through centralised NAT.
# ------------------------------------------------------------

resource "aws_route" "transit_public_to_operations" {
  route_table_id         = aws_route_table.transit_public.id
  destination_cidr_block = aws_vpc.operations.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.transit,
    aws_ec2_transit_gateway_vpc_attachment.operations
  ]
}

# Operations VPC -> Transit VPC
resource "aws_route" "operations_to_transit" {
  route_table_id         = aws_route_table.operations_private.id
  destination_cidr_block = aws_vpc.transit.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.operations
  ]
}

# Transit TGW subnet -> Operations VPC
resource "aws_route" "transit_to_operations" {
  route_table_id         = aws_route_table.transit_tgw.id
  destination_cidr_block = aws_vpc.operations.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.transit,
    aws_ec2_transit_gateway_vpc_attachment.operations
  ]
}


# ------------------------------------------------------------
# 4. APPLICATIONS VPC -> TRANSIT VPC
# ------------------------------------------------------------
# Allows Applications VPC workloads to reach Transit VPC.

resource "aws_route" "applications_to_transit" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = aws_vpc.transit.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.applications
  ]
}

# ------------------------------------------------------------
# 5. TRANSIT TGW VPC -> APPLICATIONS VPC
# ------------------------------------------------------------
# Return route from TGW attachment subnet.

resource "aws_route" "transit_to_applications" {
  route_table_id         = aws_route_table.transit_tgw.id
  destination_cidr_block = aws_vpc.applications.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.transit
  ]
}


# ------------------------------------------------------------
# 6. TRANSIT PUBLIC SUBNET -> APPLICATIONS VPC
# ------------------------------------------------------------
# Return route from the NAT Gateway's public subnet.

resource "aws_route" "transit_public_to_applications" {
  route_table_id         = aws_route_table.transit_public.id
  destination_cidr_block = aws_vpc.applications.cidr_block
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.transit
  ]
}


# ------------------------------------------------------------
# 7. TGW DEFAULT ROUTE -> TRANSIT VPC
# ------------------------------------------------------------
# Sends traffic without a more-specific TGW route to
# the Transit VPC for centralised outbound connectivity.

resource "aws_ec2_transit_gateway_route" "default_to_transit" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_route_table_id = aws_ec2_transit_gateway.main.association_default_route_table_id
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.transit.id
}
