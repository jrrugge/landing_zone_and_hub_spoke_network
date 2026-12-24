# ---------------- VPC ----------------

resource "aws_vpc" "vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  tags                 = { Name = "${var.env_name}-vpc" }
}

# ---------------- Subnets (2 per AZ) ----------------

# Private subnets: where the app servers run
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.private_a_cidr
  availability_zone = var.az_a
  tags              = { Name = "${var.env_name}-private-a" }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.private_b_cidr
  availability_zone = var.az_b
  tags              = { Name = "${var.env_name}-private-b" }
}

# TGW subnets: hold the Transit Gateway connection
resource "aws_subnet" "tgw_a" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.tgw_a_cidr
  availability_zone = var.az_a
  tags              = { Name = "${var.env_name}-tgw-a" }
}

resource "aws_subnet" "tgw_b" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.tgw_b_cidr
  availability_zone = var.az_b
  tags              = { Name = "${var.env_name}-tgw-b" }
}

#TGW attachment

# Connects this VPC to the shared hub Transit Gateway
resource "aws_ec2_transit_gateway_vpc_attachment" "tgw_attach" {
  transit_gateway_id = var.transit_gateway_id
  vpc_id             = aws_vpc.vpc.id
  subnet_ids         = [aws_subnet.tgw_a.id, aws_subnet.tgw_b.id]
  tags               = { Name = "${var.env_name}-tgw-attach" }
}

#Private route table

# Everything leaving the spoke goes to the Transit Gateway (no internet gateway here)
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block         = "0.0.0.0/0"
    transit_gateway_id = var.transit_gateway_id
  }

  # Attach to the Transit Gateway first. AWS rejects the route above otherwise
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.tgw_attach]

  tags = { Name = "${var.env_name}-private-rt" }
}

# Use this route table for both private subnets
resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private_rt.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private_rt.id
}

#Security group

# Ping from any internal network (so a failed spoke-to-spoke ping proves the TGW blocks it)
resource "aws_security_group" "app_sg" {
  name        = "${var.env_name}-app-sg"
  description = "${var.env_name} test instance: ping from internal networks"
  vpc_id      = aws_vpc.vpc.id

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

  tags = { Name = "${var.env_name}-app-sg" }
}

#Role for Session Manager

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

# Latest Amazon Linux 2023 (SSM agent built in)
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Private test server: no public IP, no SSH key, reached only through Session Manager
resource "aws_instance" "app_a" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private_a.id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_ec2_role.name

  #Require IMDSv2: Credentials on the instance can only be read with a session token
  metadata_options {
    http_tokens = "required"
  }

  #Encrypt the disk at rest
  root_block_device {
    encrypted = true
  }

  tags                   = { Name = "${var.env_name}-app-a" }
}