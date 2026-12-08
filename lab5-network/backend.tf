terraform {
  backend "s3" {
    bucket       = "gaurav-tfstate-327973844314"
    key          = "lab5-network/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
