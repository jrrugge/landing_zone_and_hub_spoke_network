#This builds the hub, the central network in the Network account that every spoke connects to
provider "aws" {
  region = var.region

  # Run as the management account, but deploy into the Network account
  # using the role AWS Organizations creates in every member account.
  assume_role {
    role_arn = "arn:aws:iam::${var.network_account_id}:role/OrganizationAccountAccessRole"
  }
}

#reads which account TF is working in, to check the switch worked before build
data "aws_caller_identity" "current" {}

#Hub VPC

resource "aws_vpc" "hub_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "hub-vpc" }
}

#Subnets

resource "aws_subnet" "hub_public_a" {
  vpc_id            = aws_vpc.hub_vpc.id
  cidr_block        = "10.0.0.0/24"
  availability_zone = "eu-west-2a"
  tags              = { Name = "hub-public-a" }
}

resource "aws_subnet" "hub_public_b" {
  vpc_id            = aws_vpc.hub_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "eu-west-2b"
  tags              = { Name = "hub-public-b" }
}

resource "aws_subnet" "hub_tgw_a" {
  vpc_id            = aws_vpc.hub_vpc.id
  cidr_block        = "10.0.10.0/28"
  availability_zone = "eu-west-2a"
  tags              = { Name = "hub-tgw-a" }
}

resource "aws_subnet" "hub_tgw_b" {
  vpc_id            = aws_vpc.hub_vpc.id
  cidr_block        = "10.0.10.16/28"
  availability_zone = "eu-west-2b"
  tags              = { Name = "hub-tgw-b" }
}

#Internet gateway, public route tables

resource "aws_internet_gateway" "hub_igw" {
  vpc_id = aws_vpc.hub_vpc.id
  tags   = { Name = "hub-igw" }
}

# Sends internet traffic to the internet gateway
resource "aws_route_table" "hub_public_rt" {
  vpc_id = aws_vpc.hub_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.hub_igw.id
  }

   # Coming back: replies to Prod and Dev (any 10.x address) go to the Transit Gateway
  route {
    cidr_block         = "10.0.0.0/8"
    transit_gateway_id = aws_ec2_transit_gateway.hub_tgw.id
  }

  # Attach the hub to the Transit Gateway first. AWS rejects the route otherwise.
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.hub_tgw_attach]

  tags = { Name = "hub-public-rt" }
}

resource "aws_route_table_association" "hub_public_a" {
  subnet_id      = aws_subnet.hub_public_a.id
  route_table_id = aws_route_table.hub_public_rt.id
}

resource "aws_route_table_association" "hub_public_b" {
  subnet_id      = aws_subnet.hub_public_b.id
  route_table_id = aws_route_table.hub_public_rt.id
}

#NAT gateway

# Public IP address for the NAT gateway
resource "aws_eip" "hub_nat_a_eip" {
  domain = "vpc"
  tags   = { Name = "hub-nat-a-eip" }
}

# Lets private servers reach the internet (but not the other way round)
resource "aws_nat_gateway" "hub_nat_a" {
  allocation_id = aws_eip.hub_nat_a_eip.id
  subnet_id     = aws_subnet.hub_public_a.id
  tags          = { Name = "hub-nat-a" }
}

#TGW route table

# Sends internet traffic from the spokes to the NAT gateway
resource "aws_route_table" "hub_tgw_rt" {
  vpc_id = aws_vpc.hub_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.hub_nat_a.id
  }

  tags = { Name = "hub-tgw-rt" }
}

resource "aws_route_table_association" "hub_tgw_a" {
  subnet_id      = aws_subnet.hub_tgw_a.id
  route_table_id = aws_route_table.hub_tgw_rt.id
}

resource "aws_route_table_association" "hub_tgw_b" {
  subnet_id      = aws_subnet.hub_tgw_b.id
  route_table_id = aws_route_table.hub_tgw_rt.id
}

#Transit Gateway

# The central router that connects the hub, Prod and Dev
resource "aws_ec2_transit_gateway" "hub_tgw" {
  description                     = "Hub transit gateway"
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  auto_accept_shared_attachments  = "enable"
  tags                            = { Name = "hub-tgw" }
}

# Connects the hub VPC to the Transit Gateway, through the two TGW subnets
resource "aws_ec2_transit_gateway_vpc_attachment" "hub_tgw_attach" {
  transit_gateway_id = aws_ec2_transit_gateway.hub_tgw.id
  vpc_id             = aws_vpc.hub_vpc.id
  subnet_ids         = [aws_subnet.hub_tgw_a.id, aws_subnet.hub_tgw_b.id]

  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false

  tags = { Name = "hub-tgw-attach" }
}

#RAM share

# A share inside the organization only
resource "aws_ram_resource_share" "hub_tgw_share" {
  name                      = "hub-tgw-share"
  allow_external_principals = false
  tags                      = { Name = "hub-tgw-share" }
}

# What is shared: the Transit Gateway
resource "aws_ram_resource_association" "hub_tgw" {
  resource_share_arn = aws_ram_resource_share.hub_tgw_share.arn
  resource_arn       = aws_ec2_transit_gateway.hub_tgw.arn
}

# Who it is shared with: every account in the Workloads OU
resource "aws_ram_principal_association" "workloads_ou" {
  resource_share_arn = aws_ram_resource_share.hub_tgw_share.arn
  principal          = var.workloads_ou_arn
}

#Transit Gateway route tables

# spoke-rt: the rules for traffic coming FROM Prod and Dev
resource "aws_ec2_transit_gateway_route_table" "spoke_rt" {
  transit_gateway_id = aws_ec2_transit_gateway.hub_tgw.id
  tags               = { Name = "spoke-rt" }
}

# hub-rt: the rules for traffic coming FROM the hub (replies going back to a spoke)
resource "aws_ec2_transit_gateway_route_table" "hub_rt" {
  transit_gateway_id = aws_ec2_transit_gateway.hub_tgw.id
  tags               = { Name = "hub-rt" }
}

# The hub's attachment follows hub-rt's rules
resource "aws_ec2_transit_gateway_route_table_association" "hub_tgw_attach" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub_tgw_attach.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.hub_rt.id
}

# spoke-rt rule 1: internet traffic from a spoke goes to the hub (and on to the NAT)
resource "aws_ec2_transit_gateway_route" "spoke_rt_to_hub" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub_tgw_attach.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spoke_rt.id
}

# spoke-rt rule 2: traffic for any internal address is dropped, so Prod can't reach Dev.
# The more specific 10.0.0.0/8 wins over 0.0.0.0/0, so internet traffic is unaffected
resource "aws_ec2_transit_gateway_route" "spoke_rt_blackhole" {
  destination_cidr_block         = "10.0.0.0/8"
  blackhole                      = true
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spoke_rt.id
}
