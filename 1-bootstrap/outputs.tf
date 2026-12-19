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
