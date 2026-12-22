variable "region" {
  description = "AWS region for the Prod network"
  type        = string
  default     = "eu-west-2"
}

variable "prod_account_id" {
  description = "AWS account ID of the Prod account"
  type        = string
  default     = "568726319213"
}