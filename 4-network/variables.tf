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