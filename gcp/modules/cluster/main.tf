terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8.0"
    }
  }
}

data "google_compute_zones" "available" {
  project = var.project_id
  region  = var.region
  status  = "UP"
}

locals {
  zones = slice(data.google_compute_zones.available.names, 0, var.zones)
}

resource "google_service_account" "nodes" {
  project      = var.project_id
  account_id   = "${var.name}-nodes"
  display_name = "${var.name}: GKE nodes"
}

resource "google_project_iam_member" "nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.nodes.email}"
}

resource "google_container_cluster" "main" {
  project             = var.project_id
  name                = var.name
  location            = var.region
  node_locations      = local.zones
  min_master_version  = var.kubernetes_version
  deletion_protection = var.deletion_protection
  resource_labels     = var.labels

  network    = google_compute_network.main.id
  subnetwork = google_compute_subnetwork.nodes.id

  remove_default_node_pool = true
  initial_node_count       = 1

  node_config {
    service_account = google_service_account.nodes.email
  }

  datapath_provider = "ADVANCED_DATAPATH"

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes = true
  }

  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic = true
    }
    ip_endpoints_config {
      enabled = false
    }
  }

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  release_channel {
    channel = "REGULAR"
  }

  maintenance_policy {
    daily_maintenance_window {
      start_time = "03:00"
    }

    maintenance_exclusion {
      exclusion_name = "no-node-upgrades"
      start_time     = timestamp()

      exclusion_options {
        scope             = "NO_MINOR_OR_NODE_UPGRADES"
        end_time_behavior = "UNTIL_END_OF_SUPPORT"
      }
    }
  }

  lifecycle {
    ignore_changes = [maintenance_policy]
  }
}

resource "google_container_node_pool" "system" {
  project        = var.project_id
  name           = "system"
  cluster        = google_container_cluster.main.id
  node_locations = local.zones
  node_count     = var.system_nodes.per_zone

  upgrade_settings {
    max_surge       = var.system_nodes.surge ? 1 : 0
    max_unavailable = var.system_nodes.surge ? 0 : 1
  }

  node_config {
    machine_type    = var.system_nodes.machine_type
    image_type      = "COS_CONTAINERD"
    disk_type       = "pd-balanced"
    disk_size_gb    = var.system_nodes.disk_gib
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    labels          = { "bree.dev/pool" = "system" }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}

resource "google_container_node_pool" "sandbox" {
  project        = var.project_id
  name           = "sandbox"
  cluster        = google_container_cluster.main.id
  node_locations = local.zones
  node_count     = var.sandbox_nodes.per_zone

  upgrade_settings {
    max_surge       = var.sandbox_nodes.surge ? 1 : 0
    max_unavailable = var.sandbox_nodes.surge ? 0 : 1
  }

  node_config {
    machine_type    = var.sandbox_nodes.machine_type
    image_type      = "COS_CONTAINERD"
    disk_type       = "pd-ssd"
    disk_size_gb    = var.sandbox_nodes.disk_gib
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    labels          = { "bree.dev/pool" = "sandbox" }

    taint {
      key    = "ate.dev/sandboxClass"
      value  = "gvisor"
      effect = "NO_SCHEDULE"
    }

    linux_node_config {
      cgroup_mode = "CGROUP_MODE_V2"
      sysctls = {
        "net.ipv4.neigh.default.gc_thresh1" = "4096"
        "net.ipv4.neigh.default.gc_thresh2" = "16384"
        "net.ipv4.neigh.default.gc_thresh3" = "32768"
        "fs.inotify.max_user_instances"     = "65536"
        "fs.inotify.max_user_watches"       = "1048576"
      }
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}
