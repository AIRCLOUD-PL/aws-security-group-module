# AWS Security Group Module Variables
#
# Conventions this catalog follows:
# - A map(object(...)) keyed by a logical name, not a list, for anything the
#   caller might have more than one of - stable keys survive reordering.
# - Validate enums (`validation { condition = contains([...], var.x) }`) instead
#   of discovering a typo at `apply` time against a real API.

variable "security_groups" {
  description = <<-EOT
    Map of security groups to create, keyed by a logical name.

    This module is standalone and independent: it is for callers that want a
    reusable security group of its own, not for the security groups other catalog
    modules (e.g. aws-vpc-module, aws-rds-module) already create inline for
    themselves. Use this module when you need a security group that outlives, or
    is shared across, the resource(s) that reference it.

    Each entry supports:
    - name                   (optional, default null) Explicit SG name. Defaults to the map key.
    - description            (required) Security group description (shown in the AWS console).
    - vpc_id                 (required) VPC the security group belongs to.
    - revoke_rules_on_delete (optional, default false) Force-detach all rules before destroying
                              the security group, useful to break a dependency cycle between
                              security groups referencing each other.
    - tags                   (optional, default {}) Additional tags merged with var.tags.
    - ingress                (optional, default {}) Map of ingress rules, keyed by logical name.
    - egress                 (optional, default {}) Map of egress rules, keyed by logical name.

    Each ingress/egress rule entry supports:
    - description                   (optional, default null) Rule description.
    - ip_protocol                    (required) IP protocol, e.g. "tcp", "udp", "icmp" or "-1" for all.
    - from_port                      (optional, default null) Start of port range. Leave null for
                                      ip_protocol = "-1" (all traffic/all ports).
    - to_port                        (optional, default null) End of port range.
    - cidr_ipv4                      (optional, default null) IPv4 CIDR the rule applies to.
    - cidr_ipv6                      (optional, default null) IPv6 CIDR the rule applies to.
    - prefix_list_id                 (optional, default null) Managed prefix list ID the rule applies to.
    - referenced_security_group_key  (optional, default null) Key into this same var.security_groups
                                      map, to reference a security group this module also creates.
    - referenced_security_group_id   (optional, default null) ID of an existing security group,
                                      created outside this module, that the rule applies to.

    Exactly one of cidr_ipv4, cidr_ipv6, prefix_list_id, referenced_security_group_key or
    referenced_security_group_id must be set per rule - this is enforced by validation below.
  EOT
  type = map(object({
    name                   = optional(string, null)
    description            = string
    vpc_id                 = string
    revoke_rules_on_delete = optional(bool, false)
    tags                   = optional(map(string), {})

    ingress = optional(map(object({
      description                   = optional(string, null)
      ip_protocol                   = string
      from_port                     = optional(number, null)
      to_port                       = optional(number, null)
      cidr_ipv4                     = optional(string, null)
      cidr_ipv6                     = optional(string, null)
      prefix_list_id                = optional(string, null)
      referenced_security_group_key = optional(string, null)
      referenced_security_group_id  = optional(string, null)
    })), {})

    egress = optional(map(object({
      description                   = optional(string, null)
      ip_protocol                   = string
      from_port                     = optional(number, null)
      to_port                       = optional(number, null)
      cidr_ipv4                     = optional(string, null)
      cidr_ipv6                     = optional(string, null)
      prefix_list_id                = optional(string, null)
      referenced_security_group_key = optional(string, null)
      referenced_security_group_id  = optional(string, null)
    })), {})
  }))
  default = {}

  validation {
    condition = alltrue(flatten([
      for sg_key, sg in var.security_groups : concat(
        [for rule_key, rule in sg.ingress : length(compact([
          rule.cidr_ipv4,
          rule.cidr_ipv6,
          rule.prefix_list_id,
          rule.referenced_security_group_key,
          rule.referenced_security_group_id,
        ])) == 1],
        [for rule_key, rule in sg.egress : length(compact([
          rule.cidr_ipv4,
          rule.cidr_ipv6,
          rule.prefix_list_id,
          rule.referenced_security_group_key,
          rule.referenced_security_group_id,
        ])) == 1]
      )
    ]))
    error_message = "Each ingress/egress rule must set exactly one of cidr_ipv4, cidr_ipv6, prefix_list_id, referenced_security_group_key or referenced_security_group_id."
  }

  validation {
    condition = alltrue(flatten([
      for sg_key, sg in var.security_groups : concat(
        [for rule_key, rule in sg.ingress :
          rule.referenced_security_group_key == null ? true : contains(keys(var.security_groups), rule.referenced_security_group_key)
        ],
        [for rule_key, rule in sg.egress :
          rule.referenced_security_group_key == null ? true : contains(keys(var.security_groups), rule.referenced_security_group_key)
        ]
      )
    ]))
    error_message = "referenced_security_group_key must reference a key present in var.security_groups."
  }
}

variable "tags" {
  description = "Tags applied to every security group created by this module, merged with each security group's own tags."
  type        = map(string)
  default     = {}
}
