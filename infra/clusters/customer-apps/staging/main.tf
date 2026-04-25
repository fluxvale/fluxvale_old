module "cluster" {
  source = "../../modules/k8s-cluster"

  cluster_name       = var.cluster_name
  cloud_provider     = var.cloud_provider
  region             = var.region
  node_size          = var.node_size
  node_count         = var.node_count
  kubernetes_version = var.kubernetes_version
}
