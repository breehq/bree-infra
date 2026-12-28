variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  description = "The cluster's name; its network and node service account are named from it."
  type        = string
}

variable "kubernetes_version" {
  description = "Substrate needs pod certificates and cluster trust bundles, GA in 1.37."
  type        = string
  default     = "1.37"
}

variable "deletion_protection" {
  description = "Refuse to destroy the cluster until this is false and applied."
  type        = bool
  default     = true
}

variable "cidrs" {
  type = object({
    nodes    = optional(string, "10.10.0.0/20")
    pods     = optional(string, "10.20.0.0/16")
    services = optional(string, "10.30.0.0/20")
  })
  default = {}
}

variable "zones" {
  description = "How many of the region's zones the nodes run in."
  type        = number
  default     = 2
}

variable "system_nodes" {
  description = "Nodes for Bree's services and Substrate's control plane."
  type = object({
    machine_type = optional(string, "e2-standard-4")
    per_zone     = optional(number, 1)
    disk_gib     = optional(number, 100)
    surge        = optional(bool, true)
  })
  default = {}
}

variable "sandbox_nodes" {
  description = "Nodes for sandbox workers, each holding one running agent, and for build executors. Not autoscaled: a node that goes away takes its awake agents with it. surge false replaces nodes without adding one first, for a project whose quota has no room for another."
  type = object({
    machine_type = optional(string, "n2-standard-16")
    per_zone     = optional(number, 1)
    disk_gib     = optional(number, 200)
    surge        = optional(bool, true)
  })
  default = {}
}

variable "labels" {
  type    = map(string)
  default = {}
}
