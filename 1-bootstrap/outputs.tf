# Values this layer shares with later layers (read with terraform_remote_state)

output "region" {
  description = "region where resources are deployed"
  value       = var.region
}

output "bucket" {
  description = "This is where tf state is stored"
  value       = aws_s3_bucket.tf_state.id
}

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "github_plan_role_arn" {
  description = "Role the pipeline uses for plans (add to GitHub as AWS_PLAN_ROLE_ARN)"
  value       = aws_iam_role.github_plan_role.arn
}

output "github_apply_role_arn" {
  description = "Role the pipeline uses for apply and destroy (add to GitHub as AWS_APPLY_ROLE_ARN)"
  value       = aws_iam_role.github_apply_role.arn
}
