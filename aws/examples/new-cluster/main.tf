terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.75"
    }
  }
}

locals {
  tags = { "bree.dev/install" = var.name }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = local.tags
  }
}

module "cluster" {
  source = "../../modules/cluster"

  name               = var.name
  api_access_cidrs   = var.api_access_cidrs
  single_nat_gateway = var.single_nat_gateway
  system_nodes       = var.system_nodes
  sandbox_nodes      = var.sandbox_nodes
  tags               = local.tags
}

module "bree" {
  source = "../../modules/bree"

  name         = var.name
  cluster_name = module.cluster.cluster_name
  snapshots    = var.snapshots
  tags         = local.tags

  database = merge(var.database, {
    vpc_id                = module.cluster.vpc_id
    subnet_ids            = module.cluster.private_subnets
    client_security_group = module.cluster.node_security_group_id
  })
}
