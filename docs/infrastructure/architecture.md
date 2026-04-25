# Infrastructure Architecture

This document describes the infrastructure layer in the FluxVale monorepo: its structure, how environments are organized, the CI pipeline, and how the pieces connect.

## Directory Structure

```
infra/
├── clusters/                 # Kubernetes cluster definitions
│   ├── modules/              # Reusable OpenTofu modules
│   │   ├── local-cluster/    # kind-based local dev cluster
│   │   └── k8s-cluster/      # Cloud K8s cluster (DigitalOcean, future: Hetzner)
│   ├── control-plane/        # Platform infrastructure clusters
│   │   ├── staging/          # Staging control-plane cluster
│   │   └── production/       # Production control-plane cluster
│   └── customer-apps/        # Customer workload clusters
│       ├── local/            # Local development (kind)
│       ├── staging/          # Staging workloads
│       └── production/       # Production workloads (multi-cluster map)
├── platform/                 # Platform-level services
│   ├── ingress/              # Traefik ingress controller
│   │   ├── values-kind.yaml  # Helm values for local kind
│   │   └── values-cloud.yaml # Helm values for cloud environments
│   ├── cert-manager/         # TLS certificate management (cloud only)
│   └── flux/                 # FluxCD GitOps configuration
├── apps/                     # App deployment templates
│   └── base/                 # K8s manifest templates (parameterized)
│       ├── deployment.yaml
│       ├── service.yaml
│       ├── ingress.yaml
│       ├── pvc.yaml
│       └── secret.yaml
└── docs/                     # Infrastructure documentation
    └── local-dns.md          # DNS setup for local development
```

## Module Architecture

### local-cluster Module

Used for local development with kind. Provisions a single-node or multi-node Kubernetes cluster on the host machine.

```
infra/clusters/modules/local-cluster/
├── main.tf       # kind_cluster resource + kubeconfig file
├── variables.tf  # cluster_name, node_count, ports, kubernetes_version
└── outputs.tf    # cluster_name, kubeconfig, kubeconfig_path, endpoint
```

Key characteristics:
- Uses the `tehcyx/kind` Terraform provider
- Sets `image = "kindest/node:${var.kubernetes_version}"` on all nodes for version pinning
- Maps host ports to Traefik's NodePorts (32080/32443) via kind `extra_port_mappings`
- Writes kubeconfig to `${path.root}/.kube/<cluster-name>-kubeconfig.yaml`

### k8s-cluster Module

Skeleton module for cloud Kubernetes clusters. Currently supports DigitalOcean, with Hetzner planned for future work.

```
infra/clusters/modules/k8s-cluster/
├── main.tf       # Placeholder (cloud provisioning deferred)
├── variables.tf  # cluster_name, cloud_provider, region, node_size, etc.
└── outputs.tf    # cluster_name, endpoint, kubeconfig
```

This module is a placeholder. Cloud cluster provisioning is deferred until proper credential management (SOPS) is in place.

## Environment Layout

Each environment is a self-contained OpenTofu configuration with its own state:

### Local (`customer-apps/local/`)

```hcl
# Uses the local-cluster module
module "cluster" {
  source             = "../../modules/local-cluster"
  cluster_name       = var.cluster_name
  node_count         = var.node_count
  http_port          = var.http_port
  https_port         = var.https_port
  kubernetes_version = var.kubernetes_version
}
```

Single cluster, no cloud provider credentials needed.

### Staging (`control-plane/staging/`, `customer-apps/staging/`)

```hcl
# Uses the k8s-cluster module
module "cluster" {
  source         = "../../modules/k8s-cluster"
  cluster_name   = var.cluster_name
  cloud_provider = var.cloud_provider
  region         = var.region
  node_size      = var.node_size
  node_count     = var.node_count
}
```

One cluster per directory. Variables come from `terraform.tfvars`.

### Production (`control-plane/production/`, `customer-apps/production/`)

```hcl
# Production uses a map of clusters
variable "clusters" {
  type = map(object({
    cloud_provider = string
    region         = string
    size           = string
    count          = number
  }))
}
```

Production manages multiple clusters via `for_each`, enabling multi-region deployments from a single configuration:

```hcl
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
```

## Ingress Architecture

### Local (kind)

```
HTTP:  Browser (:80)  ──► kind extra_port_mapping ──► NodePort :32080 ──► Traefik ──► Service ──► Pod
HTTPS: Browser (:443) ──► kind extra_port_mapping ──► NodePort :32443 ──► Traefik ──► Service ──► Pod
```

kind doesn't support `LoadBalancer` services, so Traefik uses `NodePort`. The kind config maps host ports to the NodePort values.

### Cloud (DigitalOcean)

```
Browser ──► DigitalOcean LoadBalancer ──► Traefik Service (LoadBalancer) ──► Pod
```

Cloud environments use `service.type: LoadBalancer` which provisions a DigitalOcean load balancer automatically. TLS termination is handled by cert-manager with Let's Encrypt (to be configured in a future ticket).

## K8s Manifest Templates

The `infra/apps/base/` directory contains parameterized Kubernetes manifests. These are templates with `{{PLACEHOLDER}}` syntax that the Deployer service (future) will render with per-app values:

| Template | Purpose |
|----------|---------|
| `deployment.yaml` | App container deployment |
| `service.yaml` | Internal service discovery |
| `ingress.yaml` | Traefik routing rules |
| `pvc.yaml` | Persistent volume claims |
| `secret.yaml` | Environment variable secrets |

These are not applied directly — they serve as the base for the deployment pipeline.

## CI Pipeline

Infrastructure changes are validated by `.github/workflows/infra-ci.yml`. Three lint jobs run independently based on which files changed:

| Job | Triggers |
|-----|----------|
| `lint-opentofu` | `**/*.tf`, `**/*.tfvars`, `.tool-versions` |
| `lint-helm` | `infra/platform/ingress/**`, `infra/platform/cert-manager/**`, `.tool-versions` |
| `lint-k8s` | `infra/apps/base/**`, `.tool-versions` |

Change detection uses `dorny/paths-filter` in `.github/workflows/ci.yml`, so only the relevant lint jobs run for a given change.

### OpenTofu Validation

Runs `tofu fmt -check` on every `.tf` file (via `find`), then `tofu init -backend=false && tofu validate` in each directory that contains `.tf` files.

### Helm Validation

Pulls the upstream chart (`helm pull --untar`) and runs `helm lint` with project values files. This catches schema errors like invalid properties or misconfigured values.

### K8s Validation

Uses `yq` to verify YAML syntax on the template files. Full schema validation with kubeconform isn't possible because the templates contain `{{PLACEHOLDER}}` syntax that isn't valid K8s resource JSON Schema.

## Tool Version Management

All infrastructure CLI tools are pinned in `.tool-versions` at the repo root:

```
opentofu 1.9.1
kubectl  1.31.0
kind     0.26.0
helm     3.17.0
flux2    2.5.1
```

CI uses `jdx/mise-action@v2` to install exact versions. Local developers should use mise or asdf with the same `.tool-versions` file.

## Security Considerations

- **No credentials in git** — Cloud provider credentials will be managed via SOPS (not yet implemented)
- **Kubeconfig files are gitignored** — `.kube/` and `*kubeconfig*` patterns in `infra/.gitignore`
- **Local cluster uses root** — `podSecurityContext: runAsUser: 0` in `values-kind.yaml` is acceptable for local dev only; cloud configs drop all capabilities
- **TLS** — Cloud environments will use cert-manager + Let's Encrypt; local dev has no TLS termination

## Future Work

These items are out of scope for the current PR but planned for upcoming tickets:

- **SOPS integration** — Encrypt cloud provider credentials in git
- **Hetzner support** — Add `hetzner` as a `cloud_provider` option
- **FluxCD GitOps** — Auto-deploy from git pushes via `infra/platform/flux/`
- **Deployer service** — Render `infra/apps/base/` templates with per-app parameters
- **Monitoring** — Prometheus + Grafana stack via Helm
- **K8s schema validation** — Validate rendered templates with kubeconform once the Deployer exists
