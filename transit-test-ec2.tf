# Latest Amazon Linux 2023 AMI
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Security group
resource "aws_security_group" "network_test" {
  name        = "${var.cluster_name}-network-test"
  description = "Allow HTTP from EKS VPC"
  vpc_id      = aws_vpc.transit.id

  ingress {
    description = "HTTP from EKS VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.applications.cidr_block]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.cluster_name}-network-test-sg"
  }
}

# EC2 test web server
resource "aws_instance" "network_test" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.transit_public_a.id
  vpc_security_group_ids = [aws_security_group.network_test.id]

  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    dnf install -y nginx
    echo "Hello from Network VPC via Transit Gateway" \
      > /usr/share/nginx/html/index.html
    systemctl enable nginx
    systemctl start nginx
  EOF

  tags = {
    Name = "${var.cluster_name}-network-test"
  }
}

output "network_test_private_ip" {
  value = aws_instance.network_test.private_ip
}