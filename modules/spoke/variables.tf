variable "env_name" {
  description = "Environment name, used in every Name tag (e.g. prod, dev)"
  type        = string
}

variable "vpc_cidr" {
  description = "Address range for the spoke VPC (e.g. 10.4.0.0/16)"
  type        = string
}

variable "private_a_cidr" {
  description = "Private subnet in AZ a (app servers)"
  type        = string
}

variable "private_b_cidr" {
  description = "Private subnet in AZ b (app servers)"
  type        = string
}

variable "tgw_a_cidr" {
  description = "Small subnet in AZ a for the Transit Gateway connection"
  type        = string
}

variable "tgw_b_cidr" {
  description = "Small subnet in AZ b for the Transit Gateway connection"
  type        = string
}

variable "transit_gateway_id" {
  description = "ID of the shared hub Transit Gateway to attach to"
  type        = string
}

variable "az_a" {
  description = "First Availability Zone"
  type        = string
  default     = "eu-west-2a"
}

variable "az_b" {
  description = "Second Availability Zone"
  type        = string
  default     = "eu-west-2b"
}