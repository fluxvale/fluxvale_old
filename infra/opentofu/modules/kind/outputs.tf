output "cluster_name" {
  description = "Name of the created cluster"
  value       = kind_cluster.this.name
}

output "kubeconfig" {
  description = "Full kubeconfig YAML for connecting to the cluster"
  value       = kind_cluster.this.kubeconfig
  sensitive   = true
}

output "kubeconfig_path" {
  description = "Path where kubeconfig is written (for scripting)"
  value       = local_file.kubeconfig.filename
}

output "endpoint" {
  description = "Cluster API server endpoint"
  value       = kind_cluster.this.endpoint
}
