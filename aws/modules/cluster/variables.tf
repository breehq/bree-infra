variable "name" {
  description = "The cluster's name; its VPC and roles are named from it."
  type        = string
}

variable "kubernetes_version" {
  description = "Substrate needs pod certificates and cluster trust bundles, GA in 1.37."
  type        = string
  default     = "1.37"
}

variable "api_access_cidrs" {
  description = "Who may reach the Kubernetes API endpoint."
  type        = list(string)
}

variable "vpc_cidr" {
  type    = string
  default = "10.42.0.0/16"
}

variable "availability_zones" {
  description = "How many AZs to spread subnets over. RDS needs at least two."
  type        = number
  default     = 2
}

variable "single_nat_gateway" {
  description = "One NAT gateway for every AZ: cheaper, but an AZ outage takes egress with it."
  type        = bool
  default     = false
}

variable "system_nodes" {
  description = "Nodes for Bree's services and Substrate's control plane."
  type = object({
    instance_types = optional(list(string), ["m7i.large"])
    count          = optional(number, 2)
  })
  default = {}
}

variable "sandbox_nodes" {
  description = "Nodes for sandbox workers: each worker holds one running agent."
  type = object({
    instance_types = optional(list(string), ["m7i.2xlarge"])
    capacity_type  = optional(string, "ON_DEMAND")
    min            = optional(number, 1)
    max            = optional(number, 4)
    desired        = optional(number, 1)
    disk_gib       = optional(number, 200)
  })
  default = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}
