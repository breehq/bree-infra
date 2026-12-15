terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8.0"
    }
  }
}

data "google_project" "current" {
  project_id = var.project_id
}

locals {
  bucket        = var.snapshots.bucket != "" ? var.snapshots.bucket : google_storage_bucket.snapshots[0].name
  registry_host = "${var.region}-docker.pkg.dev"

  principals = "principal://iam.googleapis.com/projects/${data.google_project.current.number}/locations/global/workloadIdentityPools/${var.workload_pool}/subject/ns"
  atelet     = "${local.principals}/${var.namespaces.substrate}/sa/atelet"
  api_server = "${local.principals}/${var.namespaces.substrate}/sa/ate-api-server"
  builder    = "${local.principals}/${var.namespaces.bree}/sa/bree-builder"
}

resource "google_compute_global_address" "ingress" {
  project = var.project_id
  name    = "${var.name}-ingress"
}
