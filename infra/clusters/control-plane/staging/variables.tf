variable "cluster_name" {
  description = "Name of the cluster"
  type        = string
}

variable "cloud_provider" {
  description = "Cloud provider (digitalocean, hetzner)"
  type        = string
}

variable "region" {
  description = "Provider region slug"
  type        = string
}

variable "node_size" {
  description = "Machine type for default node pool"
  type        = string
}

variable "node_count" {
  description = "Number of nodes in default pool"
  type        = number
}

variable "kubernetes_version" {
  description = "K8s version"
  type        = string
}
