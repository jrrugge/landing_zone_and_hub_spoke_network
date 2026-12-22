output "deployed_account_id" {
  description = "Account Terraform actually deployed into. Should match dev_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "dev_tgw_attach_id" {
  description = "ID of Devs's Transit Gateway attachment. 4-network uses it to route to Dev"
  value       = aws_ec2_transit_gateway_vpc_attachment.dev_tgw_attach.id
}

output "dev_app_a_private_ip" {
  description = "Private IP of the Dev test instance. Ping it from Prod to test isolation"
  value       = aws_instance.dev_app_a.private_ip
}