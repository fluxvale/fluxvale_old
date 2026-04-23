# Create a kind cluster for local development
# This uses the tehcyx/kind provider which wraps the kind CLI

resource "kind_cluster" "this" {
  name           = var.cluster_name
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"

      # Port mappings for ingress
      # Host port 80 -> node port 80 for HTTP
      extra_port_mappings {
        container_port = 80
        host_port      = var.http_port
        protocol       = "TCP"
      }

      # Host port 443 -> node port 443 for HTTPS
      extra_port_mappings {
        container_port = 443
        host_port      = var.https_port
        protocol       = "TCP"
      }
    }

    # Worker nodes
    dynamic "node" {
      for_each = range(var.node_count)
      content {
        role = "worker"
      }
    }
  }
}

# Write kubeconfig to a file for kubectl/helm access
resource "local_file" "kubeconfig" {
  content  = kind_cluster.this.kubeconfig
  filename = "${path.root}/.kube/${var.cluster_name}-kubeconfig.yaml"
}
