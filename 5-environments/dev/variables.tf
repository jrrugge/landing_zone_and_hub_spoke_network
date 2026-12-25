variable "region" {
  description = "AWS region for the Dev network"
  type        = string
  default     = "eu-west-2"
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