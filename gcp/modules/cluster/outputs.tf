output "cluster_name" {
  value = google_container_cluster.main.name
}

output "cluster_location" {
  value = google_container_cluster.main.location
}

output "workload_pool" {
  description = "The cluster's Workload Identity pool, which exists once the cluster does."
  value       = google_container_cluster.main.workload_identity_config[0].workload_pool
}

output "node_service_account" {
  value = google_service_account.nodes.email
}

output "network" {
  description = "The VPC, once its private services connection is there for Cloud SQL."
  value       = google_compute_network.main.id
  depends_on  = [google_service_networking_connection.private_services]
}
