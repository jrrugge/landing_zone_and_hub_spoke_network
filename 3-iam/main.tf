provider "aws" {
  region = var.region
}

#1. id group
#Developers identity group
data "aws_ssoadmin_instances" "main" {}

#import {
#  to = aws_identitystore_group.developers
#  id = "d-9c67b950d1/46125274-50e1-70e2-dba3-51996dde4603"
#}

resource "aws_identitystore_group" "developers" {
  display_name      = "Developers"
  description       = "IAM access group for developers"
  identity_store_id = tolist(data.aws_ssoadmin_instances.main.identity_store_ids)[0]
}
#Devops identity group
#import {
#  to = aws_identitystore_group.devops
#  id = "d-9c67b950d1/d69212c4-60b1-705b-0f24-ac8a266a6c57"
#}

resource "aws_identitystore_group" "devops" {
  display_name      = "Devops"
  description       = "IAM access group for the devops teams"
  identity_store_id = tolist(data.aws_ssoadmin_instances.main.identity_store_ids)[0]
}
#2. permission sets
locals {
  instance_arn = tolist(data.aws_ssoadmin_instances.main.arns)[0]
}

#read_only
#import {
#  to = aws_ssoadmin_permission_set.read_only
#  id = "arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-753577e9635aaf45,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

#import {
#  to = aws_ssoadmin_managed_policy_attachment.read_only
#  id = "arn:aws:iam::aws:policy/ReadOnlyAccess,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-753577e9635aaf45,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_permission_set" "read_only" {
  instance_arn = local.instance_arn
  name         = "ReadOnlyAccess"
}

resource "aws_ssoadmin_managed_policy_attachment" "read_only" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.read_only.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

#power_user
#import {
#  to = aws_ssoadmin_permission_set.power_user
#  id = "arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-7535adf9a0798cdf,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

#import {
#  to = aws_ssoadmin_managed_policy_attachment.power_user
#  id = "arn:aws:iam::aws:policy/PowerUserAccess,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-7535adf9a0798cdf,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_permission_set" "power_user" {
  instance_arn = local.instance_arn
  name         = "PowerUserAccess"
}

resource "aws_ssoadmin_managed_policy_attachment" "power_user" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.power_user.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

#admin
#import {
#  to = aws_ssoadmin_permission_set.administrator
#  id = "arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-75353beaad3d626b,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

#import {
#  to = aws_ssoadmin_managed_policy_attachment.administrator
#  id = "arn:aws:iam::aws:policy/AdministratorAccess,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-75353beaad3d626b,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_permission_set" "administrator" {
  instance_arn = local.instance_arn
  name         = "AdministratorAccess"
}

resource "aws_ssoadmin_managed_policy_attachment" "administrator" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.administrator.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

#account assignments
# Which (group) gets what access (permission set) in which account
#Devops get poweruser access to prod and non prod and admin access to network
#developers get poweruser access to dev and read only to prod, no access to network

locals {
  network_account = "768728890188"
  prod_account    = "568726319213"
  dev_account     = "537843999729"
}

#Devops access Network account with AdministratorAccess

#import {
#  to = aws_ssoadmin_account_assignment.devops_network
#  id = "d69212c4-60b1-705b-0f24-ac8a266a6c57,GROUP,768728890188,AWS_ACCOUNT,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-75353beaad3d626b,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_account_assignment" "devops_network" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.administrator.arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.devops.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.network_account
}

#Devops access Prod with PowerUserAccess

#import {
#  to = aws_ssoadmin_account_assignment.devops_prod
#  id = "d69212c4-60b1-705b-0f24-ac8a266a6c57,GROUP,568726319213,AWS_ACCOUNT,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-7535adf9a0798cdf,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_account_assignment" "devops_prod" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.power_user.arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.devops.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.prod_account
}

#Devops access Dev with PowerUserAccess ----

#import {
#  to = aws_ssoadmin_account_assignment.devops_dev
#  id = "d69212c4-60b1-705b-0f24-ac8a266a6c57,GROUP,537843999729,AWS_ACCOUNT,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-7535adf9a0798cdf,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_account_assignment" "devops_dev" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.power_user.arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.devops.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.dev_account
}

#Developers access Prod with ReadOnlyAccess

resource "aws_ssoadmin_account_assignment" "developers_prod" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.read_only.arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.developers.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.prod_account
}

#Developers (access Dev as PowerUserAccess)

#import {
#  to = aws_ssoadmin_account_assignment.developers_dev
#  id = "46125274-50e1-70e2-dba3-51996dde4603,GROUP,537843999729,AWS_ACCOUNT,arn:aws:sso:::permissionSet/ssoins-7535ad7e1530bfd5/ps-7535adf9a0798cdf,arn:aws:sso:::instance/ssoins-7535ad7e1530bfd5"
#}

resource "aws_ssoadmin_account_assignment" "developers_dev" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.power_user.arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.developers.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.dev_account
}