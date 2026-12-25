output "deployed_account_id" {
  description = "Account Terraform actually deployed into. Should match prod_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "prod_tgw_attach_id" {
  description = "ID of Prod's Transit Gateway attachment. 6-tgw-routing uses it"
  value       = module.spoke.tgw_attach_id
}

output "prod_app_a_private_ip" {
  description = "Private IP of the Prod test instance"
  value       = module.spoke.app_private_ip
}