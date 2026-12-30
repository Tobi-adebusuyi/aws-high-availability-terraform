
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.23.0, < 7.0"
    }
  }
}

provider "aws" {
  region  = "us-east-1"
  profile = "cloud-lab"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "cloud-project-1-vpc"
    Environment = "Lab"
    ManagedBy   = "Terraform"
  }
}
