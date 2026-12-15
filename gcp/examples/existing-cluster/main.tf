terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "cluster_name" {
  description = "A GKE cluster you run, at Kubernetes 1.37 or later, with Workload Identity, Dataplane V2 and its DNS endpoint."
  type        = string
}

variable "cluster_location" {
  type = string
}

variable "node_service_account" {
  description = "The service account its nodes run as."
  type        = string
}

variable "database" {
  description = "The database's network, which is the cluster's VPC with a private services connection, and its size."
  type        = any
}

module "bree" {
  source = "../../modules/bree"

  project_id           = var.project_id
  region               = var.region
  name                 = "bree"
  cluster_name         = var.cluster_name
  cluster_location     = var.cluster_location
  workload_pool        = "${var.project_id}.svc.id.goog"
  node_service_account = var.node_service_account
  database             = var.database
  labels               = { "bree-install" = "bree" }
}

output "bree" {
  value = module.bree
}
