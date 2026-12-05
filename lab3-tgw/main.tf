# ---------- VPC A (from Lab 1) ----------
data "terraform_remote_state" "vpc_a" {
  backend = "local"
  config = {
    path = "../lab1-vpc/terraform.tfstate"
  }
}

locals {
  vpc_a = data.terraform_remote_state.vpc_a.outputs
}

data "aws_vpc" "a" {
  id = local.vpc_a.vpc_id
}

data "aws_route_table" "a_public" {
  vpc_id = local.vpc_a.vpc_id
  filter {
    name   = "tag:Name"
    values = ["lab-public-rt"]
  }
}

data "aws_route_table" "a_private" {
  vpc_id = local.vpc_a.vpc_id
  filter {
    name   = "tag:Name"
    values = ["lab-private-rt"]
  }
}

# ---------- VPC B ----------
resource "aws_vpc" "b" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "lab-vpc-b" }
}

resource "aws_subnet" "b" {
  for_each = {
    "b-private-a" = { cidr = "10.20.11.0/24", az = "us-east-2a" }
    "b-private-b" = { cidr = "10.20.12.0/24", az = "us-east-2b" }
  }
  vpc_id            = aws_vpc.b.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags              = { Name = each.key }
}

resource "aws_route_table" "b" {
  vpc_id = aws_vpc.b.id
  tags   = { Name = "lab-vpc-b-rt" }
}

resource "aws_route_table_association" "b" {
  for_each       = aws_subnet.b
  subnet_id      = each.value.id
  route_table_id = aws_route_table.b.id
}

# ---------- VPC peering (Transit Gateway is blocked by an SCP on this account) ----------
resource "aws_vpc_peering_connection" "a_b" {
  vpc_id      = local.vpc_a.vpc_id
  peer_vpc_id = aws_vpc.b.id
  auto_accept = true
  tags        = { Name = "lab-peer-a-b" }
}

resource "aws_route" "a_public_to_b" {
  route_table_id            = data.aws_route_table.a_public.id
  destination_cidr_block    = aws_vpc.b.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.a_b.id
}

resource "aws_route" "a_private_to_b" {
  route_table_id            = data.aws_route_table.a_private.id
  destination_cidr_block    = aws_vpc.b.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.a_b.id
}

resource "aws_route" "b_to_a" {
  route_table_id            = aws_route_table.b.id
  destination_cidr_block    = data.aws_vpc.a.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.a_b.id
}

# ---------- Test servers ----------
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_iam_role" "ssm" {
  name = "lab3-ssm-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  name = "lab3-ssm-profile"
  role = aws_iam_role.ssm.name
}

resource "aws_security_group" "a" {
  name   = "lab3-a-sg"
  vpc_id = local.vpc_a.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "a_all" {
  security_group_id = aws_security_group.a.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "b" {
  name   = "lab3-b-sg"
  vpc_id = aws_vpc.b.id
}

resource "aws_vpc_security_group_ingress_rule" "b_ping_from_a" {
  security_group_id = aws_security_group.b.id
  cidr_ipv4         = data.aws_vpc.a.cidr_block
  ip_protocol       = "icmp"
  from_port         = -1
  to_port           = -1
}

resource "aws_vpc_security_group_egress_rule" "b_all" {
  security_group_id = aws_security_group.b.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "a" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = local.vpc_a.public_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.a.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm.name
  metadata_options {
    http_tokens = "required"
  }
  tags = { Name = "lab3-server-a" }
}

resource "aws_instance" "b" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.b["b-private-a"].id
  vpc_security_group_ids = [aws_security_group.b.id]
  metadata_options {
    http_tokens = "required"
  }
  tags = { Name = "lab3-server-b" }
}

# ---------- Outputs ----------
output "server_a_id" {
  value = aws_instance.a.id
}

output "server_b_private_ip" {
  value = aws_instance.b.private_ip
}

output "peering_id" {
  value = aws_vpc_peering_connection.a_b.id
}
