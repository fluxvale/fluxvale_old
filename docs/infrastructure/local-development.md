# Local Development Cluster

This guide covers setting up and working with the local Kubernetes development cluster using kind and OpenTofu.

## Prerequisites

Install the required tools (versions are pinned in `.tool-versions` at the repo root):

| Tool | Purpose | Install |
|------|---------|---------|
| mise / asdf | Version manager | [mise.jdx.dev](https://mise.jdx.dev) |
| OpenTofu | Infrastructure provisioning | via mise: `mise install` |
| kind | Local Kubernetes clusters | via mise: `mise install` |
| kubectl | Kubernetes CLI | via mise: `mise install` |
| helm | Kubernetes package manager | via mise: `mise install` |
| Docker | Container runtime (required by kind) | [docker.com](https://docker.com) |

```bash
# Install all tool versions at once
mise install
```

## Quick Start

```bash
# Create the cluster (takes ~60 seconds)
make dev-cluster

# Verify everything is running
export KUBECONFIG=.kube/fluxvale-dev-kubeconfig.yaml
kubectl get nodes
kubectl get pods -A

# Tear down when done
make destroy-cluster
```

## What `make dev-cluster` Does

The target runs four steps in sequence:

1. **OpenTofu init + apply** — Provisions a kind cluster via the `local-cluster` module
2. **Write kubeconfig** — Saves credentials to `.kube/fluxvale-dev-kubeconfig.yaml`
3. **Wait for nodes** — Blocks until all nodes report `Ready`
4. **Install Traefik** — Deploys the ingress controller via Helm with `values-kind.yaml`

## Cluster Topology

```
┌─────────────────────────────────────────────────┐
│  kind cluster: fluxvale-dev                      │
│                                                  │
│  ┌──────────────────┐  ┌──────────────────┐      │
│  │  control-plane    │  │  worker-0        │      │
│  │  (v1.31.0)        │  │  (v1.31.0)       │      │
│  └──────────────────┘  └──────────────────┘      │
│                                                  │
│  ┌──────────────────────────────────────────┐    │
│  │  Namespace: traefik                       │    │
│  │  ┌──────────────────────────────────┐    │    │
│  │  │  Deployment: traefik              │    │    │
│  │  │  Service: NodePort 32080 (HTTP)   │    │    │
│  │  │           NodePort 32443 (HTTPS)  │    │    │
│  │  │           Port 9000 (dashboard)   │    │    │
│  │  └──────────────────────────────────┘    │    │
│  └──────────────────────────────────────────┘    │
└─────────────────────────────────────────────────┘
```

Default configuration (1 control-plane + 1 worker) is defined in `infra/clusters/customer-apps/local/terraform.tfvars`.

## Port Mapping

Traffic flows from the host through kind's port mappings to Traefik's NodePort service:

```
Host :80 ──► kind container :32080 ──► Traefik NodePort ──► HTTP
Host :443 ─► kind container :32443 ──► Traefik NodePort ──► HTTPS
```

The mapping is configured in two places that must agree:

- **kind config** (`infra/clusters/modules/local-cluster/main.tf`): `container_port = 32080` / `32443`
- **Traefik values** (`infra/platform/ingress/values-kind.yaml`): `nodePort: 32080` / `32443`

If you change the NodePort in one place, you must change it in the other.

## Accessing the Traefik Dashboard

The dashboard is not exposed via ingress. Use port-forward:

```bash
# Forward dashboard to localhost
kubectl port-forward -n traefik deployment/traefik 9000:9000

# Open in browser
# http://localhost:9000/dashboard/
```

If port 9000 is in use (e.g., MinIO), use a different local port:

```bash
kubectl port-forward -n traefik deployment/traefik 9090:9000
# http://localhost:9090/dashboard/
```

You can also query the API directly:

```bash
curl http://localhost:9000/api/http/routers | jq .
```

## DNS Configuration

For local ingress routing to work, you need `/etc/hosts` entries (or a DNS rewrite tool). See the dedicated guide:

- [Local DNS Setup](../../infra/docs/local-dns.md)

Minimum `/etc/hosts` entries:

```
127.0.0.1 fluxvale.local
127.0.0.1 app.fluxvale.local
```

> **Note:** Infrastructure documentation lives in two locations:
> - `docs/infrastructure/` — architecture and development guides (this directory)
> - `infra/docs/` — operational runbooks collocated with infra code
>
> Future infra docs should follow this split: architecture/guides in `docs/`, operational/reference material in `infra/docs/`.

## Customizing the Cluster

Edit `infra/clusters/customer-apps/local/terraform.tfvars`:

```hcl
cluster_name       = "fluxvale-dev"    # kind cluster name
node_count         = 1                  # worker nodes (0-3)
http_port          = 80                 # host port for HTTP
https_port         = 443                # host port for HTTPS
kubernetes_version = "v1.31.0"         # kind image tag
```

After changing values, re-run `make dev-cluster` (or `make destroy-cluster` first if modifying node count or version).

## Troubleshooting

### `make dev-cluster` fails with "port already in use"

Ports 80 or 443 are occupied. Either stop the conflicting service or change the ports in `terraform.tfvars`:

```hcl
http_port  = 8080
https_port = 8443
```

### Nodes are NotReady

Wait a moment and check again:

```bash
kubectl describe node <node-name>
```

Common causes: Docker not running, insufficient resources.

### Traefik pods not starting

```bash
kubectl describe pod -n traefik -l app.kubernetes.io/name=traefik
kubectl logs -n traefik -l app.kubernetes.io/name=traefik
```

### `curl http://localhost` returns connection refused

Verify the port mapping chain:

1. Kind container port matches Traefik NodePort (both should be 32080 for HTTP)
2. Traefik service is running: `kubectl get svc -n traefik`
3. Host port is correct: check `terraform.tfvars` `http_port`

### Leftover state from a previous cluster

```bash
make destroy-cluster
rm -rf infra/clusters/customer-apps/local/.terraform
make dev-cluster
```

## Files Reference

| File | Purpose |
|------|---------|
| `infra/clusters/modules/local-cluster/` | Reusable kind cluster module |
| `infra/clusters/customer-apps/local/` | Local dev cluster config |
| `infra/platform/ingress/values-kind.yaml` | Traefik Helm values for kind |
| `infra/docs/local-dns.md` | DNS setup guide |
| `Makefile` | `dev-cluster` / `destroy-cluster` targets |
| `.tool-versions` | Pinned tool versions |
