variable "region" {
  type    = string
  default = "us-east-2"
}

variable "vpc_cidr" {
  type    = string
  default = "10.10.0.0/16"
}

variable "public_subnets" {
  type = map(object({ cidr = string, az = string }))
  default = {
    "public-a" = { cidr = "10.10.1.0/24", az = "us-east-2a" }
    "public-b" = { cidr = "10.10.2.0/24", az = "us-east-2b" }
  }
}

variable "private_subnets" {
  type = map(object({ cidr = string, az = string }))
  default = {
    "private-a" = { cidr = "10.10.11.0/24", az = "us-east-2a" }
    "private-b" = { cidr = "10.10.12.0/24", az = "us-east-2b" }
  }
}
