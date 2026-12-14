resource "google_service_account" "core" {
  project      = var.project_id
  account_id   = "${var.name}-core"
  display_name = "${var.name}: the core's database login"
}

resource "google_service_account" "substrate" {
  project      = var.project_id
  account_id   = "${var.name}-substrate"
  display_name = "${var.name}: Substrate's database login and snapshot copies"
}

resource "google_service_account" "snapshots" {
  project      = var.project_id
  account_id   = "${var.name}-snapshots"
  display_name = "${var.name}: snapshot transfers, scoped to one actor each"
}

resource "google_service_account" "executors" {
  project      = var.project_id
  account_id   = "${var.name}-executors"
  display_name = "${var.name}: build executors' registry logins"
}

resource "google_project_iam_member" "database" {
  for_each = {
    for pair in setproduct(["core", "substrate"], ["roles/cloudsql.client", "roles/cloudsql.instanceUser"]) :
    "${pair[0]} ${pair[1]}" => { who = pair[0], role = pair[1] }
  }

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${each.value.who == "core" ? google_service_account.core.email : google_service_account.substrate.email}"
}

resource "google_service_account_iam_member" "core_workload_identity" {
  for_each = toset(["bree-core", "bree-migrate"])

  service_account_id = google_service_account.core.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.workload_pool}[${var.namespaces.bree}/${each.key}]"
}

resource "google_service_account_iam_member" "substrate_workload_identity" {
  service_account_id = google_service_account.substrate.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.workload_pool}[${var.namespaces.substrate}/ate-api-server]"
}

resource "google_service_account_iam_member" "snapshots" {
  for_each = {
    substrate  = "serviceAccount:${google_service_account.substrate.email}"
    api_server = local.api_server
  }

  service_account_id = google_service_account.snapshots.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value
}

resource "google_service_account_iam_member" "executors" {
  service_account_id = google_service_account.executors.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = local.builder
}
