variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  description = "The install's name. Google Cloud resources are named from it, so it must be unique in the project."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}[a-z0-9]$", var.name))
    error_message = "name is 3 to 16 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "cluster_name" {
  description = "The GKE cluster Bree installs into."
  type        = string
}

variable "cluster_location" {
  description = "The cluster's region, or its zone."
  type        = string
}

variable "workload_pool" {
  description = "The cluster's Workload Identity pool."
  type        = string
}

variable "node_service_account" {
  description = "The service account the nodes run as, which pulls environment images."
  type        = string
}

variable "namespaces" {
  description = "Where Bree and Agent Substrate run: their service accounts get the Google identities."
  type = object({
    bree      = optional(string, "bree-system")
    substrate = optional(string, "ate-system")
  })
  default = {}
}

variable "snapshots" {
  description = "Where Substrate stores actor snapshots. Leave bucket empty to create one."
  type = object({
    bucket        = optional(string, "")
    force_destroy = optional(bool, false)
  })
  default = {}
}

variable "database" {
  description = "Postgres for Bree and Substrate. network is the cluster's VPC, with a private services connection."
  type = object({
    network             = string
    engine_version      = optional(string, "POSTGRES_17")
    tier                = optional(string, "db-custom-2-8192")
    disk_gib            = optional(number, 20)
    high_availability   = optional(bool, true)
    deletion_protection = optional(bool, true)
  })
}

variable "labels" {
  description = "Labels for the resources that take them."
  type        = map(string)
  default     = {}
}
