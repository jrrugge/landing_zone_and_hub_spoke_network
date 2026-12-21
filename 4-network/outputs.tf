output "deployed_account_id" {
  description = "Account Terraform actually deployed into. Should match network_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "hub_vpc_id" {
  description = "ID of the hub VPC, used by the Transit Gateway and spoke layers"
  value       = aws_vpc.hub_vpc.id
}