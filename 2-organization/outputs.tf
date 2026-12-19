output "org_id" {
  description = "aws organization where the resources will be managed from"
  value       = aws_organizations_organization.org.id
}

