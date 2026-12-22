terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  required_version = ">= 1.12"

  backend "s3" {
    bucket       = "tf-state-bucket-529088292338"
    key          = "5-environments/prod/terraform.tfstate"
    region       = "eu-west-2" # backend blocks only accept fixed values
    encrypt      = true
    use_lockfile = true
  }
}