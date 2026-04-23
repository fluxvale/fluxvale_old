output "cluster_name" {
  description = "Name of the created cluster"
  value       = module.cluster.cluster_name
}

output "kubeconfig" {
  description = "Kubeconfig for connecting"
  value       = module.cluster.kubeconfig
  sensitive   = true
}

output "endpoint" {
  description = "Cluster API server endpoint"
  value       = module.cluster.endpoint
}

output "cluster_id" {
  description = "Provider-specific cluster ID"
  value       = module.cluster.cluster_id
}
