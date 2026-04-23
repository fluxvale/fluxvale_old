output "cluster_name" {
  description = "Name of the created cluster"
  value       = var.cluster_name
}

output "kubeconfig" {
  description = "Kubeconfig for connecting"
  value       = "TODO: Implement when cloud cluster is created"
  sensitive   = true
}

output "endpoint" {
  description = "Cluster API server endpoint"
  value       = "TODO: Implement when cloud cluster is created"
}

output "cluster_id" {
  description = "Provider-specific cluster ID"
  value       = "TODO: Implement when cloud cluster is created"
}
