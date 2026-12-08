# AWS Security Group Module
# Creates standalone, reusable security groups from a map keyed by logical
# name, each with its own ingress/egress rules. Rules are created as separate
# aws_vpc_security_group_ingress_rule / aws_vpc_security_group_egress_rule
# resources (the AWS provider's current recommended approach) rather than as
# inline ingress/egress blocks on aws_security_group - see README Design notes.

locals {
  ingress_rules = {
    for pair in flatten([
      for sg_key, sg in var.security_groups : [
        for rule_key, rule in sg.ingress : {
          key    = "${sg_key}-${rule_key}"
          sg_key = sg_key
          rule   = rule
        }
      ]
    ]) : pair.key => pair
  }

  egress_rules = {
    for pair in flatten([
      for sg_key, sg in var.security_groups : [
        for rule_key, rule in sg.egress : {
          key    = "${sg_key}-${rule_key}"
          sg_key = sg_key
          rule   = rule
        }
      ]
    ]) : pair.key => pair
  }
}

resource "aws_security_group" "this" {
  for_each = var.security_groups

  name                   = coalesce(each.value.name, each.key)
  description            = each.value.description
  vpc_id                 = each.value.vpc_id
  revoke_rules_on_delete = each.value.revoke_rules_on_delete

  # Rules are managed entirely as separate aws_vpc_security_group_*_rule
  # resources below (the AWS provider's recommended current approach - see
  # README Design notes). Declaring ingress/egress here as explicit EMPTY
  # lists, rather than omitting them, is required: AWS's CreateSecurityGroup
  # API always auto-creates one default "allow all outbound" egress rule for
  # every new security group, and an empty (not omitted) inline egress block
  # is what makes Terraform delete that AWS-created default rule. Omitting
  # ingress/egress entirely would leave that default rule unmanaged and
  # silently present, even for a security group whose var.security_groups
  # entry declares no egress rules at all.
  ingress = []
  egress  = []

  tags = merge(var.tags, each.value.tags, {
    Name = coalesce(each.value.name, each.key)
  })
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.ingress_rules

  security_group_id = aws_security_group.this[each.value.sg_key].id
  description       = each.value.rule.description
  ip_protocol       = each.value.rule.ip_protocol
  from_port         = each.value.rule.from_port
  to_port           = each.value.rule.to_port
  cidr_ipv4         = each.value.rule.cidr_ipv4
  cidr_ipv6         = each.value.rule.cidr_ipv6
  prefix_list_id    = each.value.rule.prefix_list_id

  referenced_security_group_id = (
    each.value.rule.referenced_security_group_id != null
    ? each.value.rule.referenced_security_group_id
    : (each.value.rule.referenced_security_group_key != null
      ? aws_security_group.this[each.value.rule.referenced_security_group_key].id
    : null)
  )

  tags = var.tags
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.egress_rules

  security_group_id = aws_security_group.this[each.value.sg_key].id
  description       = each.value.rule.description
  ip_protocol       = each.value.rule.ip_protocol
  from_port         = each.value.rule.from_port
  to_port           = each.value.rule.to_port
  cidr_ipv4         = each.value.rule.cidr_ipv4
  cidr_ipv6         = each.value.rule.cidr_ipv6
  prefix_list_id    = each.value.rule.prefix_list_id

  referenced_security_group_id = (
    each.value.rule.referenced_security_group_id != null
    ? each.value.rule.referenced_security_group_id
    : (each.value.rule.referenced_security_group_key != null
      ? aws_security_group.this[each.value.rule.referenced_security_group_key].id
    : null)
  )

  tags = var.tags
}
