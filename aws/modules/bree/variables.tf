variable "name" {
  description = "The install's name. AWS resources are named from it, so it must be unique in the account and Region."
  type        = string
}

variable "cluster_name" {
  description = "The EKS cluster Bree installs into. It needs the EKS Pod Identity Agent add-on."
  type        = string
}

variable "namespaces" {
  description = "Where Bree and Agent Substrate run: their service accounts get the AWS roles."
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
    prefix        = optional(string, "")
    force_destroy = optional(bool, false)
  })
  default = {}
}

variable "database" {
  description = "Postgres for Bree and Substrate. With create false, bring your own and hand its connection strings to the install."
  type = object({
    create                  = optional(bool, true)
    engine_version          = optional(string, "18")
    instance_class          = optional(string, "db.t4g.medium")
    allocated_storage       = optional(number, 20)
    multi_az                = optional(bool, true)
    backup_retention_period = optional(number, 7)
    deletion_protection     = optional(bool, true)
    skip_final_snapshot     = optional(bool, false)
    vpc_id                  = optional(string, "")
    subnet_ids              = optional(list(string), [])
    client_security_group   = optional(string, "")
  })
  default = {}

  validation {
    condition     = !var.database.create || (var.database.vpc_id != "" && length(var.database.subnet_ids) >= 2 && var.database.client_security_group != "")
    error_message = "A created database needs vpc_id, at least two subnet_ids and the client_security_group allowed to reach it."
  }
}

variable "registry" {
  description = "Environment images in ECR. Repositories are created on first push under <name>/environments/."
  type = object({
    untagged_expiry_days = optional(number, 7)
  })
  default = {}
}

variable "tags" {
  description = "Tags for every resource this creates."
  type        = map(string)
  default     = {}
}
