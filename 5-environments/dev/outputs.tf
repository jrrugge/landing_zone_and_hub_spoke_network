output "deployed_account_id" {
  description = "Account Terraform actually deploys into. Should match dev_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "dev_tgw_attach_id" {
  description = "ID of Dev's Transit Gateway attachment. 6-tgw-routing uses it"
  value       = module.spoke.tgw_attach_id
}

output "dev_app_a_private_ip" {
  description = "Private IP of the Dev test instance. Ping it from Prod to test isolation"
  value       = module.spoke.app_private_ip
}