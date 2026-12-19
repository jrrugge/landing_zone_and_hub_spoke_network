provider "aws" {
  region = var.region
}

# One-time import of an existing organization
# - Existing org: replace the ID with yours, apply once, then delete this block.
# - New account:  delete this block; terraform apply will create the org.

#import {
#  to = aws_organizations_organization.org
#  id = "o-hqevq91ec9"
#}

resource "aws_organizations_organization" "org" {
  feature_set = "ALL"

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
  ]

  aws_service_access_principals = [
    "account.amazonaws.com",
    "cloudtrail.amazonaws.com",
    "iam.amazonaws.com",
    "ram.amazonaws.com",
    "sso.amazonaws.com",
  ]

  lifecycle {
    prevent_destroy = true
  }
}


#OU
locals {
  top_level_ous = {
    infrastructure = { name = "Infrastructure", id = "ou-f6xr-8e6c6to9" }
    workloads      = { name = "Workloads", id = "ou-f6xr-hfo6y1we" }
  }

  workload_child_ous = {
    prod     = { name = "Prod OU", id = "ou-f6xr-9qfwr93y" }
    non_prod = { name = "Non-Prod OU", id = "ou-f6xr-wwkqdy85" }
  }
}

#loop through top level ou's to import and create
#import {
#  for_each = local.top_level_ous
#  to       = aws_organizations_organizational_unit.top_level[each.key]
#  id       = each.value.id
#}

resource "aws_organizations_organizational_unit" "top_level" {
  for_each  = local.top_level_ous
  name      = each.value.name
  parent_id = aws_organizations_organization.org.roots[0].id

  lifecycle {
    prevent_destroy = true
  }
}

#loop through child ou's
#import {
#  for_each = local.workload_child_ous
#  to       = aws_organizations_organizational_unit.workload_children[each.key]
#  id       = each.value.id
#}

resource "aws_organizations_organizational_unit" "workload_children" {
  for_each  = local.workload_child_ous
  name      = each.value.name
  parent_id = aws_organizations_organizational_unit.top_level["workloads"].id

  lifecycle {
    prevent_destroy = true
  }
}

#Accounts
#Netowrk Account(Parent OU = Infrastructure)
#import {
#  to = aws_organizations_account.network
#  id = "768728890188"
#}

resource "aws_organizations_account" "network" {
  name      = "Network"
  email     = "jrrugge+networkops@gmail.com"
  parent_id = aws_organizations_organizational_unit.top_level["infrastructure"].id

  lifecycle {
    prevent_destroy = true
  }
}

#dev account
#import {
#  to = aws_organizations_account.dev
#  id = "537843999729"
#}

resource "aws_organizations_account" "dev" {
  name      = "Dev"
  email     = "jrrugge+dev@gmail.com"
  parent_id = aws_organizations_organizational_unit.workload_children["non_prod"].id

  lifecycle {
    prevent_destroy = true
  }

}

#prod account
#import {
#  to = aws_organizations_account.prod
#  id = "568726319213"
#}

resource "aws_organizations_account" "prod" {
  name      = "Prod"
  email     = "jrrugge+prod@gmail.com"
  parent_id = aws_organizations_organizational_unit.workload_children["prod"].id

  lifecycle {
    prevent_destroy = true
  }
}


#Service Control Policies (SCP's)

#Cloud Trail
