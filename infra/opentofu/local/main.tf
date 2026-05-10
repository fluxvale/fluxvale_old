module "cluster" {
  source = "../modules/kind"

  cluster_name       = var.cluster_name
  node_count         = var.node_count
  http_port          = var.http_port
  https_port         = var.https_port
  kubernetes_version = var.kubernetes_version
}
