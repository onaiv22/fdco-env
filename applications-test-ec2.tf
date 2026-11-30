# Latest Amazon Linux 2023 AMI for x86 instances
data "aws_ami" "applications_test" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Security group: allow HTTP testing from Operations VPC
resource "aws_security_group" "applications_test" {
  name        = "fdco-applications-test-sg"
  description = "Allow test HTTP traffic from Operations VPC"
  vpc_id      = aws_vpc.applications.id

  ingress {
    description = "HTTP test from Operations VPC"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["10.20.0.0/16"]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "fdco-applications-test-sg"
  }
}

# IAM role for Systems Manager
resource "aws_iam_role" "applications_test_ssm" {
  name = "fdco-applications-test-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "applications_test_ssm" {
  role       = aws_iam_role.applications_test_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "applications_test_ssm" {
  name = "fdco-applications-test-ssm-profile"
  role = aws_iam_role.applications_test_ssm.name
}

# Private Linux EC2 instance in Applications VPC
resource "aws_instance" "applications_test" {
  ami                    = data.aws_ami.applications_test.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private_a.id
  vpc_security_group_ids = [aws_security_group.applications_test.id]
  iam_instance_profile   = aws_iam_instance_profile.applications_test_ssm.name

  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_size = 10
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = <<-EOF
    #!/bin/bash
    mkdir -p /opt/fdco-test
    echo "Hello from Applications VPC via Transit Gateway" > /opt/fdco-test/index.html

    cat > /etc/systemd/system/fdco-test.service <<'SERVICE'
    [Unit]
    Description=FCDO HTTP connectivity test
    After=network.target

    [Service]
    Type=simple
    ExecStart=/usr/bin/python3 -m http.server 8080 --bind 0.0.0.0 --directory /opt/fdco-test
    Restart=always

    [Install]
    WantedBy=multi-user.target
    SERVICE

    systemctl daemon-reload
    systemctl enable --now fdco-test.service
  EOF

  depends_on = [
    aws_iam_role_policy_attachment.applications_test_ssm,
    aws_route.eks_default_egress
  ]

  tags = {
    Name = "fdco-applications-test"
    Role = "TransitGatewayConnectivityTest"
  }
}

output "applications_test_private_ip" {
  description = "Private IP of Applications VPC test EC2"
  value       = aws_instance.applications_test.private_ip
}
