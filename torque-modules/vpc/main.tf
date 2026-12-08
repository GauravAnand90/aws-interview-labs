terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = "interview-lab"
      ManagedBy = "torque"
    }
  }
}

variable "region" {
  type    = string
  default = "us-east-2"
}

variable "vpc_name" {
  type    = string
  default = "torque-vpc"
}

variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = var.vpc_name }
}

resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 11)
  availability_zone = "${var.region}a"
  tags              = { Name = "${var.vpc_name}-private-a" }
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "subnet_id" {
  value = aws_subnet.private_a.id
}
