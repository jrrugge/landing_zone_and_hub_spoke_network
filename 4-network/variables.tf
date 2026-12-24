variable "region" {
  description = "region to deploy resources"
  type        = string
  default     = "eu-west-2"
}

variable "network_account_id" {
  description = "AWS account ID of the Network account (hub)"
  type        = string
  default     = "768728890188"
}

variable "workloads_ou_arn" {
  description = "Workloads OU (holds Prod and Dev). The Transit Gateway is shared with every account in it"
  type        = string
  default     = "arn:aws:organizations::529088292338:ou/o-hqevq91ec9/ou-f6xr-hfo6y1we"
}

variable "member_role_name" {
  description = "Role used in the target account. The pipeline sets TerraformPlanRole (read-only) for plans"
  type        = string
  default     = "OrganizationAccountAccessRole"
}