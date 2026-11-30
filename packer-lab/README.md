# Packer Golden AMI Build – AWS

## What happens when we run `packer build .`?

1. **Find Base AMI:** Packer finds the latest matching Amazon Linux 2023 AMI.
2. **Launch EC2:** Packer launches a temporary `t3.micro` EC2 instance in AWS region `eu-west-2`.
3. **Connect via SSH:** Packer connects to the temporary EC2 instance over SSH.
4. **Run Ansible:** Ansible executes `playbook.yml` to install Nginx and enable it at startup.
5. **Create Golden AMI:** Packer creates a new AMI named `fdco-golden-ami-<timestamp>`.
6. **Clean Up:** Packer terminates the temporary EC2 instance and removes temporary build resources.

## Build Command

```bash
packer build .
```

## Key Concepts

- **Packer:** Automates creation of machine images.
- **Ansible:** Installs and configures software within the image.
- **Golden AMI:** A reusable, preconfigured machine image.
- **Terraform:** Can deploy EC2 instances using the resulting AMI.

## FCDO / Zscaler Relevance

The same approach can be used to bundle Zscaler agents into golden AMIs. Packer builds the image, while Ansible installs and configures the required agent.

**Note:** The completed AMI and its EBS snapshots remain in AWS after the build and may incur storage charges until deleted.