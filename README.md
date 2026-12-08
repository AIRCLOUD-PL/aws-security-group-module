<p align="center">
  <a href="https://aircloud.com.pl"><img src=".github/assets/banner.png" alt="AIRCLOUD: DevOps, cloud and AI engineering" width="100%"></a>
</p>

# aws-security-group-module

**AWS security group Terraform module — standalone, reusable security groups and their rules, aws 6.x, CI-validated.**

[![CI](https://github.com/AIRCLOUD-PL/aws-security-group-module/actions/workflows/ci.yml/badge.svg)](https://github.com/AIRCLOUD-PL/aws-security-group-module/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/AIRCLOUD-PL/aws-security-group-module?sort=semver)](https://github.com/AIRCLOUD-PL/aws-security-group-module/releases)

This Terraform module creates one or more standalone AWS security groups (`aws_security_group`) from a map keyed by logical name, each with its own ingress and egress rules managed as separate `aws_vpc_security_group_ingress_rule` / `aws_vpc_security_group_egress_rule` resources.

**This module is not for security groups other catalog modules already create for themselves.** `aws-vpc-module`, `aws-rds-module` and similar modules create and own their own inline security groups where that makes sense. Reach for this module when a caller needs an independent, reusable security group — shared across several resources, or managed on its own release cadence — rather than one tied to a single other module's lifecycle.

## Features

- **Any number of security groups in one call**: `security_groups` is a map keyed by logical name, each with its own `ingress`/`egress` rule maps (also keyed by logical name).
- **Three ways to target a rule**: a CIDR (`cidr_ipv4`/`cidr_ipv6`), a managed prefix list (`prefix_list_id`), or another security group — either one this module also creates (`referenced_security_group_key`, resolved to that group's ID automatically) or an existing one from elsewhere (`referenced_security_group_id`). Exactly one must be set per rule, enforced by validation.
- **Modern, decoupled rule resources**: rules are `aws_vpc_security_group_ingress_rule` / `aws_vpc_security_group_egress_rule`, not the deprecated inline `ingress`/`egress` blocks on `aws_security_group` — see [Design notes](#design-notes).
- **Cross-group references resolve within the same module call**: a rule in one security group can reference another security group in the same `security_groups` map by key, with the dependency handled by Terraform automatically.

## Usage

Pin the module to a release tag:

```hcl
module "app_sg" {
  source = "git::https://github.com/AIRCLOUD-PL/aws-security-group-module.git?ref=v1.0.0"

  security_groups = {
    web = {
      description = "Web tier: HTTPS from the internet"
      vpc_id      = "vpc-0123456789abcdef0"

      ingress = {
        https = {
          ip_protocol = "tcp"
          from_port   = 443
          to_port     = 443
          cidr_ipv4   = "0.0.0.0/0"
        }
      }

      egress = {
        all = {
          ip_protocol = "-1"
          cidr_ipv4   = "0.0.0.0/0"
        }
      }
    }
  }
}
```

All inputs and outputs are listed in the generated reference below ([Inputs](#inputs), [Outputs](#outputs)). Worked examples live in [`examples/`](examples/).

## Design notes

### Separate rule resources, not inline blocks

This module manages rules with `aws_vpc_security_group_ingress_rule` and `aws_vpc_security_group_egress_rule` — the AWS provider's current recommended approach — instead of the deprecated inline `ingress`/`egress` blocks on `aws_security_group`. Separate rule resources each get their own resource address, their own lifecycle, and avoid the well-known "diff explosion" problem where changing one rule in an inline block forces Terraform to recompute the entire set.

`aws_security_group.this` still declares `ingress = []` and `egress = []` explicitly (not omitted). This is required, not cosmetic: AWS's `CreateSecurityGroup` API always auto-creates one default "allow all outbound" egress rule for every new security group, and an explicit empty inline block is what makes Terraform delete that default rule at creation. Omitting the attributes entirely would leave the AWS-created default rule unmanaged and silently present — including for a security group whose `security_groups` entry declares no `egress` rules at all, which should mean no outbound traffic, not an unmanaged default allow-all.

## Security Features

- **No default-allow-all surprise**: as described above, the AWS-created default egress rule is actively removed, not left in place — a security group with an empty `egress` map genuinely has no outbound rules.
- **No implicit CIDR**: every rule requires an explicit, single target (CIDR, prefix list, or security group) — there is no module-level default like `0.0.0.0/0`.
- **Exactly-one-target validation**: a rule that accidentally sets two targets (e.g. both a CIDR and a `referenced_security_group_id`) fails at `plan` time with a clear error, instead of producing an AWS API error or a confusing combined-match rule.
- **Cross-reference checked against the same call**: `referenced_security_group_key` is validated against the keys actually present in `security_groups`, catching a typo before `apply`.

## Examples

See the [examples](./examples/) directory for complete usage examples:

- [Basic](./examples/basic/) — one security group, HTTPS ingress from the internet, all egress.
- [Complete](./examples/complete/) — a three-tier (web/app/db) setup where each tier only accepts traffic from the tier in front of it via `referenced_security_group_key`, plus a rule referencing an existing security group via `referenced_security_group_id`.

## Contributing

See the [catalog-wide contribution guide](https://github.com/AIRCLOUD-PL/.github/blob/main/.github/CONTRIBUTING.md) — this repo inherits it automatically and doesn't need its own copy.

## License

MIT — see [LICENSE](LICENSE).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.75.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_security_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_security_groups"></a> [security\_groups](#input\_security\_groups) | Map of security groups to create, keyed by a logical name.<br/><br/>This module is standalone and independent: it is for callers that want a<br/>reusable security group of its own, not for the security groups other catalog<br/>modules (e.g. aws-vpc-module, aws-rds-module) already create inline for<br/>themselves. Use this module when you need a security group that outlives, or<br/>is shared across, the resource(s) that reference it.<br/><br/>Each entry supports:<br/>- name                   (optional, default null) Explicit SG name. Defaults to the map key.<br/>- description            (required) Security group description (shown in the AWS console).<br/>- vpc\_id                 (required) VPC the security group belongs to.<br/>- revoke\_rules\_on\_delete (optional, default false) Force-detach all rules before destroying<br/>                          the security group, useful to break a dependency cycle between<br/>                          security groups referencing each other.<br/>- tags                   (optional, default {}) Additional tags merged with var.tags.<br/>- ingress                (optional, default {}) Map of ingress rules, keyed by logical name.<br/>- egress                 (optional, default {}) Map of egress rules, keyed by logical name.<br/><br/>Each ingress/egress rule entry supports:<br/>- description                   (optional, default null) Rule description.<br/>- ip\_protocol                    (required) IP protocol, e.g. "tcp", "udp", "icmp" or "-1" for all.<br/>- from\_port                      (optional, default null) Start of port range. Leave null for<br/>                                  ip\_protocol = "-1" (all traffic/all ports).<br/>- to\_port                        (optional, default null) End of port range.<br/>- cidr\_ipv4                      (optional, default null) IPv4 CIDR the rule applies to.<br/>- cidr\_ipv6                      (optional, default null) IPv6 CIDR the rule applies to.<br/>- prefix\_list\_id                 (optional, default null) Managed prefix list ID the rule applies to.<br/>- referenced\_security\_group\_key  (optional, default null) Key into this same var.security\_groups<br/>                                  map, to reference a security group this module also creates.<br/>- referenced\_security\_group\_id   (optional, default null) ID of an existing security group,<br/>                                  created outside this module, that the rule applies to.<br/><br/>Exactly one of cidr\_ipv4, cidr\_ipv6, prefix\_list\_id, referenced\_security\_group\_key or<br/>referenced\_security\_group\_id must be set per rule - this is enforced by validation below. | <pre>map(object({<br/>    name                   = optional(string, null)<br/>    description            = string<br/>    vpc_id                 = string<br/>    revoke_rules_on_delete = optional(bool, false)<br/>    tags                   = optional(map(string), {})<br/><br/>    ingress = optional(map(object({<br/>      description                   = optional(string, null)<br/>      ip_protocol                   = string<br/>      from_port                     = optional(number, null)<br/>      to_port                       = optional(number, null)<br/>      cidr_ipv4                     = optional(string, null)<br/>      cidr_ipv6                     = optional(string, null)<br/>      prefix_list_id                = optional(string, null)<br/>      referenced_security_group_key = optional(string, null)<br/>      referenced_security_group_id  = optional(string, null)<br/>    })), {})<br/><br/>    egress = optional(map(object({<br/>      description                   = optional(string, null)<br/>      ip_protocol                   = string<br/>      from_port                     = optional(number, null)<br/>      to_port                       = optional(number, null)<br/>      cidr_ipv4                     = optional(string, null)<br/>      cidr_ipv6                     = optional(string, null)<br/>      prefix_list_id                = optional(string, null)<br/>      referenced_security_group_key = optional(string, null)<br/>      referenced_security_group_id  = optional(string, null)<br/>    })), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every security group created by this module, merged with each security group's own tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_security_group_arns"></a> [security\_group\_arns](#output\_security\_group\_arns) | Map of logical security group name to its ARN. |
| <a name="output_security_group_ids"></a> [security\_group\_ids](#output\_security\_group\_ids) | Map of logical security group name to its ID. |
| <a name="output_security_group_names"></a> [security\_group\_names](#output\_security\_group\_names) | Map of logical security group name to its actual AWS name (the name key, or the explicit name override). |
<!-- END_TF_DOCS -->
