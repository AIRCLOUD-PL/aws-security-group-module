# AWS Security Group Module Outputs
#
# Never output a secret value, even marked `sensitive = true`, unless the
# caller genuinely cannot get it any other way. An identifier (ARN, ID,
# self_link) is almost always enough - prefer that to re-exposing a value
# through Terraform state readers that don't need it.

output "security_group_ids" {
  description = "Map of logical security group name to its ID."
  value       = { for k, sg in aws_security_group.this : k => sg.id }
}

output "security_group_arns" {
  description = "Map of logical security group name to its ARN."
  value       = { for k, sg in aws_security_group.this : k => sg.arn }
}

output "security_group_names" {
  description = "Map of logical security group name to its actual AWS name (the name key, or the explicit name override)."
  value       = { for k, sg in aws_security_group.this : k => sg.name }
}
