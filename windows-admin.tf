# Security group for the Windows administration server
resource "aws_security_group" "windows_admin" {
  name        = "fdco-windows-admin-sg"
  description = "Security group for Windows AD administration"
  vpc_id      = aws_vpc.operations.id

  # No inbound internet access.
  # SSM Session Manager does not require inbound ports.

  egress {
    description = "Outbound connectivity"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "fdco-windows-admin-sg"
  }
}

# IAM role for Systems Manager
resource "aws_iam_role" "windows_ssm" {
  name = "fdco-windows-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "windows_ssm" {
  role       = aws_iam_role.windows_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "windows_ssm" {
  name = "fdco-windows-ssm-profile"
  role = aws_iam_role.windows_ssm.name
}

# Windows Server 2022 administration instance
resource "aws_instance" "windows_admin" {
  ami                    = "ami-0f8292b0be10bc733"
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.operations_private_a.id
  vpc_security_group_ids = [aws_security_group.windows_admin.id]
  iam_instance_profile   = aws_iam_instance_profile.windows_ssm.name

  associate_public_ip_address = false

  root_block_device {
    volume_size = 50
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "fdco-windows-admin"
    Role = "ActiveDirectoryAdministration"
  }

  depends_on = [
    aws_iam_role_policy_attachment.windows_ssm,
    aws_route.operations_default_egress
  ]
}