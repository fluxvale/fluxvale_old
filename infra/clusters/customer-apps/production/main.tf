# Production manages all customer workload clusters in one directory.
# Each cluster is a module call with its own configuration.

module "clusters" {
  source   = "../../modules/k8s-cluster"
  for_each = var.clusters

  cluster_name       = "fluxvale-apps-${each.key}"
  cloud_provider     = each.value.cloud_provider
  region             = each.value.region
  node_size          = each.value.size
  node_count         = each.value.count
  kubernetes_version = var.kubernetes_version
}
