# Values the spoke hands back to the environment that calls it

output "vpc_id" {
  description = "ID of the spoke VPC"
  value       = aws_vpc.vpc.id
}

output "tgw_attach_id" {
  description = "ID of the spoke's Transit Gateway attachment (used by 6-tgw-routing)"
  value       = aws_ec2_transit_gateway_vpc_attachment.tgw_attach.id
}

output "app_private_ip" {
  description = "Private IP of the test instance (used for the ping test)"
  value       = aws_instance.app_a.private_ip
}