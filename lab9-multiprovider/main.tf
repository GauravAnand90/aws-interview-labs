terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-2"
  default_tags {
    tags = { Project = "interview-lab", ManagedBy = "terraform" }
  }
}

provider "aws" {
  alias  = "west"
  region = "us-west-2"
  default_tags {
    tags = { Project = "interview-lab", ManagedBy = "terraform" }
  }
}

variable "enable_west" {
  type    = bool
  default = false
}

module "east" {
  source = "./modules/vpc"
  name   = "lab9-east"
  cidr   = "10.50.0.0/16"
}

module "west" {
  source = "./modules/vpc"
  count  = var.enable_west ? 1 : 0
  providers = {
    aws = aws.west
  }
  name = "lab9-west"
  cidr = "10.60.0.0/16"
}

output "east" {
  value = { vpc_id = module.east.vpc_id, az = module.east.region_az }
}

output "west" {
  value = var.enable_west ? { vpc_id = module.west[0].vpc_id, az = module.west[0].region_az } : null
}
