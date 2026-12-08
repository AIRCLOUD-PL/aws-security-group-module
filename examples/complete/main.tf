# Each example must independently pass `terraform init -backend=false && terraform validate`
# - this catalog's shared CI only validates the module root, not examples/, so this
# is the only check that catches an example going stale. No real credentials needed.

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
}

# Three security groups that reference each other by logical key: a web tier
# open to the internet on 443, an app tier that only accepts traffic from the
# web tier's security group, and a database tier that only accepts traffic
# from the app tier - plus one rule referencing an existing SG created
# outside this module (e.g. a bastion host).
module "this" {
  source = "../../"

  security_groups = {
    web = {
      description = "Web tier: HTTPS from the internet"
      vpc_id      = "vpc-0123456789abcdef0"

      ingress = {
        https = {
          description = "HTTPS from the internet"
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

    app = {
      description = "App tier: only reachable from the web tier"
      vpc_id      = "vpc-0123456789abcdef0"

      ingress = {
        from_web = {
          description                   = "App port from the web tier security group"
          ip_protocol                   = "tcp"
          from_port                     = 8080
          to_port                       = 8080
          referenced_security_group_key = "web"
        }
        from_bastion = {
          description                  = "SSH from an existing bastion security group"
          ip_protocol                  = "tcp"
          from_port                    = 22
          to_port                      = 22
          referenced_security_group_id = "sg-0123456789abcdef0"
        }
      }

      egress = {
        all = {
          ip_protocol = "-1"
          cidr_ipv4   = "0.0.0.0/0"
        }
      }
    }

    db = {
      description = "Database tier: only reachable from the app tier"
      vpc_id      = "vpc-0123456789abcdef0"

      ingress = {
        from_app = {
          description                   = "PostgreSQL from the app tier security group"
          ip_protocol                   = "tcp"
          from_port                     = 5432
          to_port                       = 5432
          referenced_security_group_key = "app"
        }
      }

      # No egress rules declared - this security group allows no outbound
      # traffic at all (AWS's implicit default egress rule is only created
      # by aws_security_group when the inline egress block is omitted
      # entirely; this module always manages egress explicitly via
      # aws_vpc_security_group_egress_rule, so an empty egress map here
      # really does mean "no outbound traffic").
    }
  }

  tags = {
    Environment = "production"
  }
}
