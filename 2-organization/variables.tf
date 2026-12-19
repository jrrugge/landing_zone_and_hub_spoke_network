variable "region" {
  description = "region to deploy resources"
  type        = string
  default     = "eu-west-2"
}

variable "allowed_regions" {
  description = "Regions workload accounts may use (primary + DR)"
  type        = list(string)
  default     = ["eu-west-2", "eu-west-1"]
}

