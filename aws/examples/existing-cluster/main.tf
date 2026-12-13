terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.75"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type = string
}

variable "cluster_name" {
  description = "An EKS cluster you run, at Kubernetes 1.37 or later, with the EKS Pod Identity Agent add-on."
  type        = string
}

variable "database" {
  description = "Where to create Postgres, or create = false to bring your own."
  type        = any
}

module "bree" {
  source = "../../modules/bree"

  name         = "bree"
  cluster_name = var.cluster_name
  database     = var.database
}

output "bree" {
  value = {
    cluster_name      = module.bree.cluster_name
    region            = module.bree.region
    snapshot_location = module.bree.snapshot_location
    registry          = module.bree.registry
    database          = module.bree.database
    roles             = module.bree.roles
    executor_role     = module.bree.executor_role
  }
}
