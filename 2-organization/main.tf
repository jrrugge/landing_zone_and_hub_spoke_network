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


#Service Control Policies
#deny-internet-gateways (in Workloads OU - prod + dev accounts)
import {
  to = aws_organizations_policy.deny_internet_gateways
  id = "p-3ov66ak0"
}

import {
  to = aws_organizations_policy_attachment.deny_internet_gateways
  id = "ou-f6xr-hfo6y1we:p-3ov66ak0"
}

data "aws_iam_policy_document" "deny_internet_gateways" {
  statement {
    sid       = "DenyDirectInternetAccess"
    effect    = "Deny"
    actions   = ["ec2:CreateInternetGateway", "ec2:AttachInternetGateway", "ec2:CreateEgressOnlyInternetGateway"]
    resources = ["*"]
  }
}

resource "aws_organizations_policy" "deny_internet_gateways" {
  name        = "deny-internet-gateways"
  description = "Forces all internet traffic through the hub"
  content     = data.aws_iam_policy_document.deny_internet_gateways.json
}

resource "aws_organizations_policy_attachment" "deny_internet_gateways" {
  policy_id = aws_organizations_policy.deny_internet_gateways.id
  target_id = aws_organizations_organizational_unit.top_level["workloads"].id
}

#Protect-cloudtrail
import {
  to = aws_organizations_policy.protect_cloudtrail
  id = "p-wf8g9q8o"
}

import {
  to = aws_organizations_policy_attachment.protect_cloudtrail
  id = "r-f6xr:p-wf8g9q8o"
}

data "aws_iam_policy_document" "protect_cloudtrail" {
  statement {
    sid       = "ProtectCloudTrail"
    effect    = "Deny"
    actions   = ["cloudtrail:StopLogging", "cloudtrail:DeleteTrail", "cloudtrail:UpdateTrail", "cloudtrail:PutEventSelectors"]
    resources = ["*"]
  }
}

resource "aws_organizations_policy" "protect_cloudtrail" {
  name        = "Protect-cloudtrail"
  description = "Stops anyone switching off the audit log"
  content     = data.aws_iam_policy_document.protect_cloudtrail.json
}

resource "aws_organizations_policy_attachment" "protect_cloudtrail" {
  policy_id = aws_organizations_policy.protect_cloudtrail.id
  target_id = aws_organizations_organization.org.roots[0].id
}

#DenyLeaveAndCloseAccount - root
#import {
#  to = aws_organizations_policy.deny_leave_and_close
#  id = "p-wzezn0hy"
#}

#import {
#  to = aws_organizations_policy_attachment.deny_leave_and_close
#  id = "r-f6xr:p-wzezn0hy"
#}

data "aws_iam_policy_document" "deny_leave_and_close" {
  statement {
    sid       = "DenyLeaveAndClose"
    effect    = "Deny"
    actions   = ["organizations:LeaveOrganization", "account:CloseAccount"]
    resources = ["*"]
  }
}

resource "aws_organizations_policy" "deny_leave_and_close" {
  name        = "DenyLeaveAndCloseAccount"
  description = "Stops accounts leaving the organization or being closed"
  content     = data.aws_iam_policy_document.deny_leave_and_close.json
}

resource "aws_organizations_policy_attachment" "deny_leave_and_close" {
  policy_id = aws_organizations_policy.deny_leave_and_close.id
  target_id = aws_organizations_organization.org.roots[0].id
}

#deny-outside-london (Workloads OU)
#import {
#  to = aws_organizations_policy.deny_outside_london
#  id = "p-0s53ojvo"
#}

data "aws_iam_policy_document" "deny_outside_london" {
  statement {
    effect = "Deny"
    not_actions = [
      "account:*", "acm:*", "aws-portal:*", "billing:*", "budgets:*", "ce:*",
      "cloudfront:*", "consolidatedbilling:*", "cur:*", "freetier:*",
      "globalaccelerator:*", "health:*", "iam:*", "invoicing:*", "kms:*",
      "networkmanager:*", "organizations:*", "payments:*", "pricing:*",
      "route53:*", "route53domains:*", "s3:GetAccountPublic*",
      "s3:ListAllMyBuckets", "s3:PutAccountPublic*", "shield:*", "sts:*",
      "support:*", "tax:*", "trustedadvisor:*", "waf:*", "wafv2:*",
    ]
    resources = ["*"]

    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestedRegion"
      values   = ["eu-west-2", "eu-west-1"]
    }
  }
}

resource "aws_organizations_policy" "deny_outside_london" {
  name        = "deny-outside-london"
  description = "Blocks regional services outside London and Ireland"
  content     = data.aws_iam_policy_document.deny_outside_london.json
}

resource "aws_organizations_policy_attachment" "deny_outside_london" {
  policy_id = aws_organizations_policy.deny_outside_london.id
  target_id = aws_organizations_organizational_unit.top_level["workloads"].id
}

#Cloud Trail
data "aws_caller_identity" "current" {}

locals {
  trail_name   = "org-trail"
  trail_bucket = "aws-cloudtrail-logs-529088292338"
  trail_arn    = "arn:aws:cloudtrail:${var.region}:${data.aws_caller_identity.current.account_id}:trail/${local.trail_name}"
}

#One-time imports
#import {
#  to = aws_s3_bucket.cloudtrail
#  id = local.trail_bucket
#}

#import {
#  to = aws_s3_bucket_policy.cloudtrail
#  id = local.trail_bucket
#}

#import {
#  to = aws_cloudtrail.org
#  id = local.trail_arn
#}

#log bucket
resource "aws_s3_bucket" "cloudtrail" {
  bucket = local.trail_bucket

  lifecycle {
    prevent_destroy = true
  }
}

#Bucket policy to allow CloudTrail to write logs for this acc and whole org
data "aws_iam_policy_document" "cloudtrail_bucket" {
  statement {
    sid       = "AWSCloudTrailAclCheck20150319"
    effect    = "Allow"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.cloudtrail.arn]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid       = "AWSCloudTrailWrite20150319"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.cloudtrail.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid       = "AWSCloudTrailOrganizationWrite20150319"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.cloudtrail.arn}/AWSLogs/${aws_organizations_organization.org.id}/*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

resource "aws_s3_bucket_policy" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  policy = data.aws_iam_policy_document.cloudtrail_bucket.json
}

#the trail
resource "aws_cloudtrail" "org" {
  name                          = local.trail_name
  s3_bucket_name                = aws_s3_bucket.cloudtrail.id
  is_organization_trail         = true
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true

  depends_on = [aws_s3_bucket_policy.cloudtrail]
  
  #log all mngnt events - read and write
  advanced_event_selector {
    name = "Management events selector"

    field_selector {
      field  = "eventCategory"
      equals = ["Management"]
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}