output "applications_vpc_id" {
  value = aws_vpc.applications.id
}

output "transit_vpc_id" {
  value = aws_vpc.transit.id
}



output "private_subnet_ids" {
  value = [
    aws_subnet.private_a.id,
    aws_subnet.private_b.id
  ]
}

