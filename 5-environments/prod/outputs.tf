output "deployed_account_id" {
  description = "Account Terraform actually deployed into. Should match prod_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "prod_tgw_attach_id" {
  description = "ID of Prod's Transit Gateway attachment. 4-network uses it to route to Prod"
  value       = aws_ec2_transit_gateway_vpc_attachment.prod_tgw_attach.id
}

output "prod_app_a_private_ip" {
  description = "Private IP of the Prod test instance"
  value       = aws_instance.prod_app_a.private_ip
}