resource "google_storage_bucket" "snapshots" {
  count = var.snapshots.bucket == "" ? 1 : 0

  project                     = var.project_id
  name                        = "${var.project_id}-${var.name}-snapshots"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.snapshots.force_destroy
  labels                      = var.labels

  soft_delete_policy {
    retention_duration_seconds = 0
  }
}

resource "google_storage_bucket_iam_member" "snapshots" {
  for_each = {
    for pair in setproduct(["substrate", "api_server", "snapshots"], ["roles/storage.objectAdmin", "roles/storage.bucketViewer"]) :
    "${pair[0]} ${pair[1]}" => { who = pair[0], role = pair[1] }
  }

  bucket = local.bucket
  role   = each.value.role
  member = {
    substrate  = "serviceAccount:${google_service_account.substrate.email}"
    api_server = local.api_server
    snapshots  = "serviceAccount:${google_service_account.snapshots.email}"
  }[each.value.who]
}
