// To avoid going out to the internet to access s3 we are creating an endpoint 
// Also updating the route table so it know how to route s3 bound traffic

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.applications.id
  service_name      = "com.amazonaws.eu-west-2.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    aws_route_table.private.id
  ]

  tags = {
    Name = "${var.cluster_name}-s3-endpoint"
  }
}
