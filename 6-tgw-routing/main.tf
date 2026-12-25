
#6-tgw-routing
#Connects the spoke attachments (Prod, Dev) to the Transit Gateway route tables:
#- spokes are associated with spoke-rt  (internet via the hub, spoke-to-spoke blocked)
#- spokes propagate their ranges into hub-rt  (so replies find the right spoke)
#
#Kept separate from 4-network because it needs the spokes to exist first.
#Run after 5-environments; destroy before them.
#The TGW route tables live in the Network account, so deploy is pointed there

provider "aws" {
  region = var.region

  assume_role {
    role_arn = "arn:aws:iam::${var.network_account_id}:role/${var.member_role_name}"
  }
}

#Tell transit gateway to apply rules to prod and dev accounts
#Read the spoke attachment IDs
#Read the other layers' outputs

# Route table IDs from the network layer
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "tf-state-bucket-529088292338"
    key    = "4-network/terraform.tfstate"
    region = "eu-west-2"
  }

  # Placeholders so plans still work before 4-network is built
  defaults = {
    spoke_rt_id = "tgw-rtb-not-built-yet"
    hub_rt_id   = "tgw-rtb-not-built-yet"
  }
}

# Prod's attachment ID
data "terraform_remote_state" "prod" {
  backend = "s3"
  config = {
    bucket = "tf-state-bucket-529088292338"
    key    = "5-environments/prod/terraform.tfstate"
    region = "eu-west-2"
  }

  # Placeholder so plans still work before Prod is built
  defaults = {
    prod_tgw_attach_id = "tgw-attach-not-built-yet"
  }
}

# Dev's attachment ID
data "terraform_remote_state" "dev" {
  backend = "s3"
  config = {
    bucket = "tf-state-bucket-529088292338"
    key    = "5-environments/dev/terraform.tfstate"
    region = "eu-west-2"
  }

  # Placeholder so plans still work before Dev is built
  defaults = {
    dev_tgw_attach_id = "tgw-attach-not-built-yet"
  }
}

#Spokes use spoke-rt

# Prod's traffic follows spoke-rt (internet → hub, other VPCs and dropped)
resource "aws_ec2_transit_gateway_route_table_association" "prod" {
  transit_gateway_attachment_id  = data.terraform_remote_state.prod.outputs.prod_tgw_attach_id
  transit_gateway_route_table_id = data.terraform_remote_state.network.outputs.spoke_rt_id
}

# Dev's traffic follows spoke-rt too
resource "aws_ec2_transit_gateway_route_table_association" "dev" {
  transit_gateway_attachment_id  = data.terraform_remote_state.dev.outputs.dev_tgw_attach_id
  transit_gateway_route_table_id = data.terraform_remote_state.network.outputs.spoke_rt_id
}

#Spokes advertise their ranges into hub-rt

# hub-rt learns Prod's range, so replies can find Prod
resource "aws_ec2_transit_gateway_route_table_propagation" "prod" {
  transit_gateway_attachment_id  = data.terraform_remote_state.prod.outputs.prod_tgw_attach_id
  transit_gateway_route_table_id = data.terraform_remote_state.network.outputs.hub_rt_id
}

# hub-rt learns Dev's range, so replies can find Dev
resource "aws_ec2_transit_gateway_route_table_propagation" "dev" {
  transit_gateway_attachment_id  = data.terraform_remote_state.dev.outputs.dev_tgw_attach_id
  transit_gateway_route_table_id = data.terraform_remote_state.network.outputs.hub_rt_id
}

#name spoke attachments in network accounts
#tags set in the Prod and Dev accounts won't show up here

resource "aws_ec2_tag" "prod_attach_name" {
  resource_id = data.terraform_remote_state.prod.outputs.prod_tgw_attach_id
  key         = "Name"
  value       = "prod-tgw-attach"
}

resource "aws_ec2_tag" "dev_attach_name" {
  resource_id = data.terraform_remote_state.dev.outputs.dev_tgw_attach_id
  key         = "Name"
  value       = "dev-tgw-attach"
}