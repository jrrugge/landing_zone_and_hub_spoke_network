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

moved {
  from = aws_vpc.hub
  to   = aws_vpc.hub_vpc
}
moved {
  from = aws_subnet.public_a
  to   = aws_subnet.hub_public_a
}
moved {
  from = aws_subnet.public_b
  to   = aws_subnet.hub_public_b
}
moved {
  from = aws_subnet.tgw_a
  to   = aws_subnet.hub_tgw_a
}
moved {
  from = aws_subnet.tgw_b
  to   = aws_subnet.hub_tgw_b
}
moved {
  from = aws_internet_gateway.hub
  to   = aws_internet_gateway.hub_igw
}
moved {
  from = aws_route_table.public
  to   = aws_route_table.hub_public_rt
}
moved {
  from = aws_route_table_association.public_a
  to   = aws_route_table_association.hub_public_a
}
moved {
  from = aws_route_table_association.public_b
  to   = aws_route_table_association.hub_public_b
}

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

#NAT gateway ----------------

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

