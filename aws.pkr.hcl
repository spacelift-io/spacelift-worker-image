packer {
  required_plugins {
    # Exact pin (INC-435): HashiCorp release credentials were stolen on 2026-12-05.
    # Only move to a newer release after checking its tag, changelog and announcement.
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = "= 1.8.4"
    }

    amazon-ami-management = {
      version = "= 1.6.1"
      source  = "github.com/wata727/amazon-ami-management"
    }
  }
}

variable "ami_name_prefix" {
  type    = string
  default = "spacelift-{{timestamp}}"
}

variable "ami_regions" {
  type = list(string)
  default = [
    "ap-northeast-1",
    "ap-northeast-2",
    "ap-northeast-3",
    "ap-southeast-1",
    "ap-southeast-2",
    "ap-south-1",
    "ca-central-1",
    "eu-central-1",
    "eu-central-2",
    "eu-west-1",
    "eu-west-2",
    "eu-west-3",
    "eu-north-1",
    "sa-east-1",
    "us-east-1",
    "us-east-2",
    "us-west-1",
    "us-west-2",
  ]
}

variable "source_ami_architecture" {
  type    = string
  default = "x86_64"
}

variable "source_ami_owners" {
  type    = list(string)
  default = ["137112412989"] # defaults to Amazon for Amazon Linux, see https://docs.aws.amazon.com/AmazonECR/latest/userguide/amazon_linux_container_image.html
}

variable "ami_groups" {
  type    = list(string)
  default = ["all"]
}

variable "ami_users" {
  type        = list(string)
  description = "AWS account IDs to share the (private) AMI with as an explicit launch permission."
  default     = []
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "encrypt_boot" {
  type    = bool
  default = true
}

variable "shared_credentials_file" {
  type    = string
  default = null
}

variable "subnet_filter" {
  type    = map(string)
  default = null
}

variable "additional_tags" {
  type    = map(string)
  default = {}
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "vpc_id" {
  type    = string
  default = null
}

source "amazon-ebs" "spacelift" {
  source_ami_filter {
    filters = {
      virtualization-type = "hvm"
      name                = "al2023-ami-minimal-*-kernel-6.1-${var.source_ami_architecture}"
      root-device-type    = "ebs"
      architecture        = var.source_ami_architecture
    }
    owners      = var.source_ami_owners
    most_recent = true
  }

  launch_block_device_mappings {
    device_name           = "/dev/xvda"
    volume_size           = 8
    volume_type           = "gp3"
    delete_on_termination = true
  }

  ami_name        = "${var.ami_name_prefix}-${var.source_ami_architecture}"
  ami_regions     = var.ami_regions
  ami_groups      = var.ami_groups
  ami_users       = var.ami_users
  ami_description = <<EOT
Spacelift AMI built for ${var.source_ami_architecture}-based private worker pools.
It contains all the neccessary tools to run Spacelift workers.
More information: https://docs.spacelift.io.
EOT

  shared_credentials_file   = var.shared_credentials_file
  encrypt_boot              = var.encrypt_boot
  instance_type             = var.instance_type
  ssh_username              = "ec2-user"
  ssh_clear_authorized_keys = true

  vpc_id = var.vpc_id
  region = var.region

  deprecate_at = timeadd(timestamp(), "8736h") # 52 weeks (1 year)

  dynamic "subnet_filter" {
    for_each = var.subnet_filter == null ? [] : [1]
    content {
      filters   = var.subnet_filter
      most_free = true
      random    = false
    }
  }

  tags = merge(var.additional_tags, {
    Architecture = var.source_ami_architecture
    Name         = "Spacelift AMI"
    Purpose      = "Spacelift"
    BaseAMI      = "{{ .SourceAMI }}"
  })
}

build {
  sources = ["source.amazon-ebs.spacelift"]

  provisioner "file" {
    source      = "aws/configs/"
    destination = "/tmp"
  }

  provisioner "shell" {
    scripts = [
      "shared/scripts/data-directories.sh",
      "aws/scripts/dnf-update.sh",
      "aws/scripts/system-deps.sh",
      "shared/scripts/logrotate.sh",
      "aws/scripts/docker.sh",
      "shared/scripts/gvisor.sh",
      "aws/scripts/cloudwatch-agent.sh",
      "aws/scripts/ssm-agent.sh"
    ]
  }

  post-processor "amazon-ami-management" {
    # Deregister old AMIs, keep only the latest 180.
    regions = var.ami_regions
    tags = {
      Name = "Spacelift AMI"
    }
    keep_days = 420
  }

  post-processor "manifest" {
    output = "manifest_aws_${var.source_ami_architecture}.json"
  }
}
