output "cluster_name" {
  description = "Name of the created cluster"
  value       = module.cluster.cluster_name
}

output "kubeconfig" {
  description = "Full kubeconfig YAML for connecting to the cluster"
  value       = module.cluster.kubeconfig
  sensitive   = true
}

output "kubeconfig_path" {
  description = "Path where kubeconfig is written"
  value       = module.cluster.kubeconfig_path
}

output "endpoint" {
  description = "Cluster API server endpoint"
  value       = module.cluster.endpoint
}
