#!/usr/bin/env bash
set -euo pipefail

targets=(
  aws_vpc.transit
  aws_vpc.applications
  aws_vpc.operations
  aws_ec2_transit_gateway_vpc_attachment.transit
  aws_ec2_transit_gateway_vpc_attachment.applications
  aws_ec2_transit_gateway_vpc_attachment.operations
  aws_nat_gateway.transit
  aws_route.operations_default_egress
  aws_route.eks_default_egress
  aws_route.applications_to_transit
  aws_route.operations_to_transit
  aws_route.transit_public_internet
  aws_route.transit_tgw_to_nat
  aws_route.transit_public_to_applications
  aws_route.transit_public_to_operations
  aws_route.transit_to_applications
  aws_route.transit_to_operations
  aws_ec2_transit_gateway_route.default_to_transit
  aws_route_table_association.private_a
  aws_route_table_association.private_b
  aws_route_table_association.operations_private_a
  aws_route_table_association.operations_private_b
  aws_route_table_association.transit_public_a
  aws_route_table_association.transit_tgw_a
)

args=()
for target in "${targets[@]}"; do
  args+=("-target=$target")
done

terraform plan "${args[@]}" -out=networking.tfplan  
