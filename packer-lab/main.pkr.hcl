packer {
  required_plugins {
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = ">= 1.0.0"
    }

    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = ">= 1.0.0"
    }
  }
}

source "amazon-ebs" "golden_ami" {
  region                                    = "eu-west-2"
  instance_type                             = "t3.micro"
  ssh_username                              = "ec2-user"
  subnet_id                                 = "subnet-0aec69436a8357092"
  associate_public_ip_address               = true
  ssh_interface                             = "public_ip"
  temporary_security_group_source_public_ip = false

  temporary_security_group_source_cidrs = [
    "95.147.155.130/32"
  ]


  source_ami_filter {
    filters = {
      name                = "al2023-ami-2023.*-x86_64"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }

    owners      = ["amazon"]
    most_recent = true
  }

  ami_name = "fdco-golden-ami-{{timestamp}}"
}

build {
  sources = ["source.amazon-ebs.golden_ami"]

  provisioner "ansible" {
    playbook_file = "./playbook.yml"
    user          = "ec2-user"
  }
}