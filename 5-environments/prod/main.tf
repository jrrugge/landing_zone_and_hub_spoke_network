# Run as the management account, deploy into the Prod account
# via the shared role - AWS Organizations creates in every member account.
provider "aws" {
  region = var.region

  assume_role {
    role_arn = "arn:aws:iam::${var.prod_account_id}:role/${var.member_role_name}"
  }
}

data "aws_caller_identity" "current" {}

# Reads which account Terraform is working in
# Gets the Transit Gateway ID from 4-network's state file
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "tf-state-bucket-529088292338"
    key    = "4-network/terraform.tfstate"
    region = "eu-west-2"
  }

  # Placeholder so plans still work before 4-network is built
  defaults = {
    hub_tgw_id = "tgw-not-built-yet"
  }
}

# The Prod spoke definition - VPC, subnets, TGW attachment, route table and ec2 instance
module "spoke" {
  source = "../../modules/spoke"

  env_name           = "prod"
  vpc_cidr           = "10.4.0.0/16"
  private_a_cidr     = "10.4.1.0/24"
  private_b_cidr     = "10.4.2.0/24"
  tgw_a_cidr         = "10.4.10.0/28"
  tgw_b_cidr         = "10.4.10.16/28"
  transit_gateway_id = data.terraform_remote_state.network.outputs.hub_tgw_id
}