variable "cluster_name" {
  description = "Name of the kind cluster"
  type        = string
  default     = "fluxvale-dev"
}

variable "node_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 1
}

variable "http_port" {
  description = "Host port mapped to node port 80 (HTTP)"
  type        = number
  default     = 80
}

variable "https_port" {
  description = "Host port mapped to node port 443 (HTTPS)"
  type        = number
  default     = 443
}

variable "kubernetes_version" {
  description = "Kind image tag for K8s version"
  type        = string
  default     = "v1.31.0"
}
