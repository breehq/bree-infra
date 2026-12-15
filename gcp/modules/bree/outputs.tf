output "project_id" {
  value = var.project_id
}

output "region" {
  value = var.region
}

output "cluster_name" {
  value = var.cluster_name
}

output "cluster_location" {
  value = var.cluster_location
}

output "snapshot_location" {
  description = "Substrate's snapshot location."
  value       = "gs://${local.bucket}/snapshots/"
}

output "snapshot_transfer_account" {
  description = "The service account Substrate's snapshot transfers are scoped from."
  value       = google_service_account.snapshots.account_id
}

output "registry" {
  description = "Where the builder pushes environment images and atelet pulls them from (the chart's registry prefixes)."
  value = {
    host   = local.registry_host
    prefix = "${local.registry_host}/${var.project_id}/${google_artifact_registry_repository.environments.repository_id}"
  }
}

output "executor_role" {
  description = "The service account executors' registry logins are issued for (the chart's registry.scopedRole)."
  value       = google_service_account.executors.email
}

output "database" {
  description = "The Postgres instance, and the IAM logins of the core and Substrate."
  value = {
    instance   = google_sql_database_instance.postgres.name
    connection = google_sql_database_instance.postgres.connection_name
    host       = google_sql_database_instance.postgres.private_ip_address
    bree       = { user = google_sql_user.iam["bree"].name, service_account = google_service_account.core.email }
    substrate  = { user = google_sql_user.iam["substrate"].name, service_account = google_service_account.substrate.email }
  }
}

output "ingress" {
  description = "The public address the load balancer takes, to point DNS at."
  value = {
    name    = google_compute_global_address.ingress.name
    address = google_compute_global_address.ingress.address
  }
}
