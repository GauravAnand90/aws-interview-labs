data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "../lab1-vpc/terraform.tfstate"
  }
}

resource "aws_route53_zone" "lab" {
  name          = "lab.internal"
  comment       = "Private zone for interview lab"
  force_destroy = true

  vpc {
    vpc_id = data.terraform_remote_state.vpc.outputs.vpc_id
  }
}

output "zone_id" {
  value = aws_route53_zone.lab.zone_id
}
