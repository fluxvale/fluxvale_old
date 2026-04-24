variable "clusters" {
  description = "Map of production clusters to create"
  type = map(object({
    cloud_provider = string
    region         = string
    size           = string
    count          = number
  }))
}

variable "kubernetes_version" {
  description = "K8s version for all production clusters"
  type        = string
  default     = "1.31.0-do.0"
}
