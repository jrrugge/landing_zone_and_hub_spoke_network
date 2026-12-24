# GitHub Actions access to AWS (OIDC)
#
# The pipeline signs in to AWS with short-lived credentials instead of stored keys.
# Two roles in the management account:
#   - github-plan-role:  read-only. Used for plans on pull requests and on main.
#   - github-apply-role: makes changes. Only from the approved "production" environment.
# Each role can only step into the member accounts (Network, Prod, Dev) - it has
# no access to change anything in the management account itself.

locals {
  state_bucket_arn = aws_s3_bucket.tf_state.arn
}

#1. Trust GitHub's login tokens


data "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
}

# 2. Plan role (read-only)

data "aws_iam_policy_document" "github_plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only pull requests and the main branch of this one repo
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:pull_request",
        "repo:${var.github_repo}:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "github_plan_role" {
  name               = "github-plan-role"
  description        = "GitHub Actions: read-only plans"
  assume_role_policy = data.aws_iam_policy_document.github_plan_trust.json
}

data "aws_iam_policy_document" "github_plan_permissions" {
  # Step into the read-only role in each member account
  statement {
    actions   = ["sts:AssumeRole"]
    resources = ["arn:aws:iam::*:role/TerraformPlanRole"]
  }

  # Read Terraform state
  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket_arn]
  }

  statement {
    actions   = ["s3:GetObject"]
    resources = ["${local.state_bucket_arn}/*"]
  }

  # Create and remove state lock files only
  statement {
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_bucket_arn}/*.tflock"]
  }
}

resource "aws_iam_role_policy" "github_plan_permissions" {
  name   = "github-plan-permissions"
  role   = aws_iam_role.github_plan_role.id
  policy = data.aws_iam_policy_document.github_plan_permissions.json
}

# 3. Apply role (makes changes)

data "aws_iam_policy_document" "github_apply_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only jobs running in the approved "production" environment
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:environment:production"]
    }
  }
}

resource "aws_iam_role" "github_apply_role" {
  name               = "github-apply-role"
  description        = "GitHub Actions: apply and destroy the network layers"
  assume_role_policy = data.aws_iam_policy_document.github_apply_trust.json
}

data "aws_iam_policy_document" "github_apply_permissions" {
  # Step into the member accounts to build there
  statement {
    actions   = ["sts:AssumeRole"]
    resources = ["arn:aws:iam::*:role/OrganizationAccountAccessRole"]
  }

  # Read and write Terraform state
  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket_arn]
  }

  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_bucket_arn}/*"]
  }
}

resource "aws_iam_role_policy" "github_apply_permissions" {
  name   = "github-apply-permissions"
  role   = aws_iam_role.github_apply_role.id
  policy = data.aws_iam_policy_document.github_apply_permissions.json
}

# 4. Read-only role in each member account, for plans

provider "aws" {
  alias  = "network"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${var.network_account_id}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "prod"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${var.prod_account_id}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "dev"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${var.dev_account_id}:role/OrganizationAccountAccessRole"
  }
}

# Trust: only the plan role in the management account
data "aws_iam_policy_document" "terraform_plan_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.github_plan_role.arn]
    }
  }
}

resource "aws_iam_role" "network_plan_role" {
  provider           = aws.network
  name               = "TerraformPlanRole"
  description        = "Read-only access for pipeline plans"
  assume_role_policy = data.aws_iam_policy_document.terraform_plan_trust.json
}

resource "aws_iam_role_policy_attachment" "network_plan_read_only" {
  provider   = aws.network
  role       = aws_iam_role.network_plan_role.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role" "prod_plan_role" {
  provider           = aws.prod
  name               = "TerraformPlanRole"
  description        = "Read-only access for pipeline plans"
  assume_role_policy = data.aws_iam_policy_document.terraform_plan_trust.json
}

resource "aws_iam_role_policy_attachment" "prod_plan_read_only" {
  provider   = aws.prod
  role       = aws_iam_role.prod_plan_role.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role" "dev_plan_role" {
  provider           = aws.dev
  name               = "TerraformPlanRole"
  description        = "Read-only access for pipeline plans"
  assume_role_policy = data.aws_iam_policy_document.terraform_plan_trust.json
}

resource "aws_iam_role_policy_attachment" "dev_plan_read_only" {
  provider   = aws.dev
  role       = aws_iam_role.dev_plan_role.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}