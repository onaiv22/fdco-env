resource "aws_directory_service_directory" "managed_ad" {
  name       = "lab.fdco.internal"
  short_name = "FDCO"
  password   = "Password123" //Administrator password for AWS Managed Microsoft AD
  edition    = "Standard"
  type       = "MicrosoftAD"

  vpc_settings {
    vpc_id = aws_vpc.operations.id

    subnet_ids = [
      aws_subnet.operations_private_a.id,
      aws_subnet.operations_private_b.id
    ]
  }

  tags = {
    Name      = "fdco-operations-managed-ad"
    VPC       = "operations"
    Component = "active-directory"
  }
}

resource "aws_directory_service_directory" "ad_connector" {
  name     = "lab.fdco.internal"
  password = "Password123"
  size     = "Small"
  type     = "ADConnector"

  connect_settings {
    customer_dns_ips = aws_directory_service_directory.managed_ad.dns_ip_addresses

    customer_username = "Admin"

    vpc_id = aws_vpc.operations.id

    subnet_ids = [
      aws_subnet.operations_private_a.id,
      aws_subnet.operations_private_b.id
    ]
  }

  tags = {
    Name      = "fdco-operations-ad-connector"
    VPC       = "operations"
    Component = "ad-connector"
  }
}