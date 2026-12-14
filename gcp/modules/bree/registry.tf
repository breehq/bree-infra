resource "google_artifact_registry_repository" "environments" {
  project       = var.project_id
  location      = var.region
  repository_id = "${var.name}-environments"
  format        = "DOCKER"
  description   = "Environment images built by ${var.name}"
  labels        = var.labels
}

resource "google_artifact_registry_repository_iam_member" "environments" {
  for_each = {
    nodes     = { role = "roles/artifactregistry.reader", member = "serviceAccount:${var.node_service_account}" }
    atelet    = { role = "roles/artifactregistry.reader", member = local.atelet }
    builder   = { role = "roles/artifactregistry.repoAdmin", member = local.builder }
    executors = { role = "roles/artifactregistry.writer", member = "serviceAccount:${google_service_account.executors.email}" }
  }

  project    = var.project_id
  location   = var.region
  repository = google_artifact_registry_repository.environments.repository_id
  role       = each.value.role
  member     = each.value.member
}
