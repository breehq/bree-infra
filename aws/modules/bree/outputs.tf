output "snapshot_location" {
  description = "Substrate's snapshot location (storage.snapshotLocation)."
  value       = "s3://${local.bucket}/${local.snapshot_root}"
}

output "snapshot_bucket" {
  value = local.bucket
}

output "region" {
  value = local.region
}

output "registry" {
  description = "Where the builder pushes environment images and atelet pulls them from (the chart's registry prefixes)."
  value = {
    host   = local.registry_host
    prefix = "${local.registry_host}/${local.registry_prefix}"
  }
}

output "database" {
  description = "The Postgres instance, and the Secrets Manager secret holding its admin login. Null when brought by the install."
  value = var.database.create ? {
    host               = aws_db_instance.postgres[0].address
    port               = aws_db_instance.postgres[0].port
    admin_secret_arn   = aws_db_instance.postgres[0].master_user_secret[0].secret_arn
    ca_cert_identifier = aws_db_instance.postgres[0].ca_cert_identifier
  } : null
}

output "roles" {
  description = "The IAM role each workload runs as, through EKS Pod Identity."
  value       = { for k, r in aws_iam_role.workload : k => r.arn }
}

output "executor_role" {
  description = "The role executors' registry credentials are scoped from (the chart's registry.scopedRole)."
  value       = aws_iam_role.executors.arn
}

output "cluster_name" {
  value = var.cluster_name
}
