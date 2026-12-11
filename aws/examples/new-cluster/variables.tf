variable "name" {
  type    = string
  default = "bree"
}

variable "region" {
  type = string
}

variable "api_access_cidrs" {
  description = "Who may reach the Kubernetes API endpoint, such as your own address as a /32."
  type        = list(string)
}

variable "single_nat_gateway" {
  type    = bool
  default = false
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
