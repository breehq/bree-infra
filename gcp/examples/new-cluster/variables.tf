variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  type    = string
  default = "bree"
}

variable "zones" {
  type    = number
  default = 2
}

variable "deletion_protection" {
  description = "Refuse to destroy the cluster until this is false and applied."
  type        = bool
  default     = true
}

variable "system_nodes" {
  type    = any
  default = {}
}

variable "sandbox_nodes" {
  type    = any
  default = {}
}

variable "snapshots" {
  type    = any
  default = {}
}

variable "database" {
  description = "Overrides for the database's size and protection; its network comes from the cluster."
  type        = any
  default     = {}
}
