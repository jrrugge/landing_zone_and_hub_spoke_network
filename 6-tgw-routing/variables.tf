variable "region" {
  description = "AWS region of the Transit Gateway"
  type        = string
  default     = "eu-west-2"
}

variable "network_account_id" {
  description = "AWS account ID of the Network account (owns the Transit Gateway)"
  type        = string
  default     = "768728890188"
}

variable "member_role_name" {
  description = "Role used in the target account. The pipeline sets TerraformPlanRole (read-only) for plans"
  type        = string
  default     = "OrganizationAccountAccessRole"
}