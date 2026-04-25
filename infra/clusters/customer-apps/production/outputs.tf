output "cluster_names" {
  description = "Names of all created clusters"
  value       = { for k, v in module.clusters : k => v.cluster_name }
}

output "kubeconfigs" {
  description = "Kubeconfigs for all clusters"
  value       = { for k, v in module.clusters : k => v.kubeconfig }
  sensitive   = true
}

output "endpoints" {
  description = "API server endpoints for all clusters"
  value       = { for k, v in module.clusters : k => v.endpoint }
}

output "cluster_ids" {
  description = "Provider-specific cluster IDs"
  value       = { for k, v in module.clusters : k => v.cluster_id }
}
