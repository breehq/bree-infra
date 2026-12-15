terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8.0"
    }
  }
}

locals {
  labels = { "bree-install" = var.name }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_project_service" "apis" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "servicenetworking.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
  ])

  service            = each.key
  disable_on_destroy = false
}

module "cluster" {
  source = "../../modules/cluster"

  project_id          = var.project_id
  region              = var.region
  name                = var.name
  zones               = var.zones
  deletion_protection = var.deletion_protection
  system_nodes        = var.system_nodes
  sandbox_nodes       = var.sandbox_nodes
  labels              = local.labels

  depends_on = [google_project_service.apis]
}

module "bree" {
  source = "../../modules/bree"

  project_id           = var.project_id
  region               = var.region
  name                 = var.name
  cluster_name         = module.cluster.cluster_name
  cluster_location     = module.cluster.cluster_location
  workload_pool        = module.cluster.workload_pool
  node_service_account = module.cluster.node_service_account
  snapshots            = var.snapshots
  labels               = local.labels

  database = merge(var.database, { network = module.cluster.network })

  depends_on = [google_project_service.apis]
}
