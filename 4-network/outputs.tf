output "deployed_account_id" {
  description = "Account Terraform actually deployed into. Should match network_account_id"
  value       = data.aws_caller_identity.current.account_id
}

output "hub_vpc_id" {
  description = "ID of the hub VPC, used by the Transit Gateway and spoke layers"
  value       = aws_vpc.hub_vpc.id
}

output "hub_tgw_id" {
  description = "ID of the Transit Gateway. The Prod and Dev layers attach to it"
  value       = aws_ec2_transit_gateway.hub_tgw.id
}

output "spoke_rt_id" {
  description = "ID of spoke-rt. Spoke attachments are associated with it"
  value       = aws_ec2_transit_gateway_route_table.spoke_rt.id
}

output "hub_rt_id" {
  description = "ID of hub-rt. Spoke ranges are propagated into it"
  value       = aws_ec2_transit_gateway_route_table.hub_rt.id
}