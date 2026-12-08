resource "aws_vpc" "lab5" {
  cidr_block           = "10.30.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "lab5-vpc", CostCenter = "interview-lab" }
}

resource "aws_subnet" "private" {
  for_each = {
    "lab5-private-a" = { cidr = "10.30.11.0/24", az = "us-east-2a" }
    "lab5-private-b" = { cidr = "10.30.12.0/24", az = "us-east-2b" }
  }
  vpc_id            = aws_vpc.lab5.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags              = { Name = each.key }
}

output "vpc_id" {
  value = aws_vpc.lab5.id
}
