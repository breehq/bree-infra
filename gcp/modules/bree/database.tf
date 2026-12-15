resource "google_sql_database_instance" "postgres" {
  project             = var.project_id
  name                = "${var.name}-pg"
  region              = var.region
  database_version    = var.database.engine_version
  deletion_protection = var.database.deletion_protection

  settings {
    tier                        = var.database.tier
    edition                     = "ENTERPRISE"
    availability_type           = var.database.high_availability ? "REGIONAL" : "ZONAL"
    disk_size                   = var.database.disk_gib
    disk_autoresize             = true
    disk_type                   = "PD_SSD"
    deletion_protection_enabled = var.database.deletion_protection
    user_labels                 = var.labels

    database_flags {
      name  = "cloudsql.iam_authentication"
      value = "on"
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = var.database.network
      ssl_mode        = "ENCRYPTED_ONLY"
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
    }
  }
}

resource "google_sql_user" "iam" {
  for_each = {
    bree      = google_service_account.core.email
    substrate = google_service_account.substrate.email
  }

  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
  name     = trimsuffix(each.value, ".gserviceaccount.com")
  type     = "CLOUD_IAM_SERVICE_ACCOUNT"

  deletion_policy = "ABANDON"
}

resource "google_sql_database" "databases" {
  for_each = toset(["bree", "atepg"])

  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
  name     = each.key

  deletion_policy = "ABANDON"

  depends_on = [google_sql_user.iam]
}
