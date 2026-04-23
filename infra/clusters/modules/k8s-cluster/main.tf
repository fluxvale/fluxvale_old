# Skeleton module for cloud Kubernetes clusters
# Currently DigitalOcean is supported, with Hetzner planned for future tickets

# Note: This is a skeleton for now. Cloud cluster provisioning is deferred
# to Ticket 1.1 when we have proper credential management via SOPS.

# Example DigitalOcean cluster (commented out):
# resource "digitalocean_kubernetes_cluster" "this" {
#   name    = var.cluster_name
#   region  = var.region
#   version = var.kubernetes_version
#
#   node_pool {
#     name       = "default-pool"
#     size       = var.node_size
#     node_count = var.node_count
#   }
# }

# Placeholder data source to validate provider works
data "digitalocean_kubernetes_versions" "this" {}
