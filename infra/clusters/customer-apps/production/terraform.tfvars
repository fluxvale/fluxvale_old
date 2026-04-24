# Production manages all customer workload clusters in one directory.
# Each cluster is a module call in main.tf with its own provider.

clusters = {
  do-ams3 = {
    cloud_provider = "digitalocean"
    region         = "ams3"
    size           = "s-4vcpu-8gb"
    count          = 2
  }
}

kubernetes_version = "1.31.0-do.0"
