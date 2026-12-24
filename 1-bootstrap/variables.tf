# Inputs for this layer. Defaults are set, so no tfvars file is needed

variable "region" {
  description = "region to deploy resources"
  type        = string
  default     = "eu-west-2"
}

variable "github_repo" {
  description = "GitHub repo (owner/name) allowed to sign in to AWS"
  type        = string
  default     = "jrrugge/landing_zone_and_hub_spoke_network"
}

variable "network_account_id" {
  description = "AWS account ID of the Network account"
  type        = string
  default     = "768728890188"
}

variable "prod_account_id" {
  description = "AWS account ID of the Prod account"
  type        = string
  default     = "568726319213"
}

variable "dev_account_id" {
  description = "AWS account ID of the Dev account"
  type        = string
  default     = "537843999729"
}

variable "member_role_name" {
  description = "Role used in the target account. The pipeline sets TerraformPlanRole (read-only) for plans"
  type        = string
  default     = "OrganizationAccountAccessRole"
}