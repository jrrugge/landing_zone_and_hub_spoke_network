# Run as the management account, but deploy into the Prod account
# via the role AWS Organizations creates in every member account.
provider "aws" {
  region = var.region

  assume_role {
    role_arn = "arn:aws:iam::${var.prod_account_id}:role/OrganizationAccountAccessRole"
  }
}

# Reads which account Terraform is working in
data "aws_caller_identity" "current" {}

#Prod vpc

# Prod's private network (from the IP plan: 10.4.0.0/16)
resource "aws_vpc" "prod_vpc" {
  cidr_block           = "10.4.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "prod-vpc" }
}

#Subnets (2 per AZ)

# Private subnets: where the app servers run
resource "aws_subnet" "prod_private_a" {
  vpc_id            = aws_vpc.prod_vpc.id
  cidr_block        = "10.4.1.0/24"
  availability_zone = "eu-west-2a"
  tags              = { Name = "prod-private-a" }
}

resource "aws_subnet" "prod_private_b" {
  vpc_id            = aws_vpc.prod_vpc.id
  cidr_block        = "10.4.2.0/24"
  availability_zone = "eu-west-2b"
  tags              = { Name = "prod-private-b" }
}

#TGW subnets: hold the Transit Gateway connection
resource "aws_subnet" "prod_tgw_a" {
  vpc_id            = aws_vpc.prod_vpc.id
  cidr_block        = "10.4.10.0/28"
  availability_zone = "eu-west-2a"
  tags              = { Name = "prod-tgw-a" }
}

resource "aws_subnet" "prod_tgw_b" {
  vpc_id            = aws_vpc.prod_vpc.id
  cidr_block        = "10.4.10.16/28"
  availability_zone = "eu-west-2b"
  tags              = { Name = "prod-tgw-b" }
}

#prod needs the tgw id which is an output of 4-network
#Read outputs from the network layer

# Gets the Transit Gateway ID from 4-network's state file
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "tf-state-bucket-529088292338"
    key    = "4-network/terraform.tfstate"
    region = "eu-west-2"
  }
}

#Transit Gateway attachment

# Connects the Prod VPC to the shared Transit Gateway
resource "aws_ec2_transit_gateway_vpc_attachment" "prod_tgw_attach" {
  transit_gateway_id = data.terraform_remote_state.network.outputs.hub_tgw_id
  vpc_id             = aws_vpc.prod_vpc.id
  subnet_ids         = [aws_subnet.prod_tgw_a.id, aws_subnet.prod_tgw_b.id]
  tags               = { Name = "prod-tgw-attach" }
}

#Private route table

# Everything leaving Prod goes to the Transit Gateway (Prod has no internet gateway)
resource "aws_route_table" "prod_private_rt" {
  vpc_id = aws_vpc.prod_vpc.id

  route {
    cidr_block         = "0.0.0.0/0"
    transit_gateway_id = data.terraform_remote_state.network.outputs.hub_tgw_id
  }

  # Attach to the Transit Gateway first. AWS rejects the route above otherwise
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.prod_tgw_attach]

  tags = { Name = "prod-private-rt" }
}

# Use this route table for both private subnets
resource "aws_route_table_association" "prod_private_a" {
  subnet_id      = aws_subnet.prod_private_a.id
  route_table_id = aws_route_table.prod_private_rt.id
}

resource "aws_route_table_association" "prod_private_b" {
  subnet_id      = aws_subnet.prod_private_b.id
  route_table_id = aws_route_table.prod_private_rt.id
}


#Security group

# Allows ping from any internal network (so a failed Prod → Dev ping proves the TGW blackhole blocks it)
resource "aws_security_group" "prod_app_sg" {
  name        = "prod-app-sg"
  description = "Prod test instance: ping from internal networks"
  vpc_id      = aws_vpc.prod_vpc.id

  ingress {
    description = "Ping from internal networks"
    protocol    = "icmp"
    from_port   = -1
    to_port     = -1
    cidr_blocks = ["10.0.0.0/8"]
  }

  egress {
    description = "All outbound (internet via the hub)"
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "prod-app-sg" }
}

# A role the EC2 instance can use
resource "aws_iam_role" "ssm_ec2_role" {
  name = "ssm-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# Gives the role the permissions Session Manager needs
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Wraps the role so it can be attached to an instance
resource "aws_iam_instance_profile" "ssm_ec2_role" {
  name = "ssm-ec2-role"
  role = aws_iam_role.ssm_ec2_role.name
}

#Test instance

# Finds the latest Amazon Linux 2023 image (it has the SSM agent built in)
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Private test server: no public IP, no SSH key, reached through Session Manager
resource "aws_instance" "prod_app_a" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.prod_private_a.id
  vpc_security_group_ids = [aws_security_group.prod_app_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_ec2_role.name

  tags = { Name = "prod-app-a" }
}