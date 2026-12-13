output "cluster_name" {
  value = module.cluster.cluster_name
}

output "region" {
  value = var.region
}

output "bree" {
  description = "What the Substrate install and Bree's chart are given."
  value = {
    cluster_name      = module.bree.cluster_name
    region            = module.bree.region
    snapshot_location = module.bree.snapshot_location
    registry          = module.bree.registry
    database          = module.bree.database
    roles             = module.bree.roles
    executor_role     = module.bree.executor_role
  }
}
