# Infrastructure Architecture

FluxVale runs on bare metal servers, not cloud-managed Kubernetes. A single **Netcup RS 2000 G12** in Nuremberg hosts the entire platform during MVP. As the product grows, new servers are added per region — each an independent k3s cluster managed by the same Ansible playbooks and FluxCD GitOps configuration.

**Bootstrap:** Ansible (server provisioning, SSH hardening, k3s install)
**App deployment:** FluxCD GitOps (commits trigger cluster sync)
**Edge:** Cloudflare (DNS, CDN, TLS, DDoS)
**Container orchestration:** k3s (lightweight Kubernetes)
**Ingress:** Traefik (bundled with k3s)
**Database:** CloudNativePG (in-cluster PostgreSQL)

---

## Directory Structure

```
infra/
├── secrets/                  # Platform secrets configuration (fnox.toml)
│   └── fnox.toml             # References to Bitwarden Secrets Manager
├── ansible/                  # Server provisioning (Ansible playbooks)
│   ├── inventory.yml         # Per-region inventory groups
│   ├── playbooks/
│   │   └── bootstrap.yml     # Full server setup: SSH, UFW, k3s, platform charts
│   ├── roles/
│   │   ├── ssh/              # SSH hardening: key-only auth, secure ciphers
│   │   ├── ufw/              # Default-deny firewall with 22/80/443 allow
│   │   ├── fail2ban/         # SSH brute-force protection
│   │   ├── k3s_prereqs/      # Swap disable, kernel modules, sysctl tuning
│   │   ├── k3s/              # k3s install, kubeconfig fetch
│   │   ├── namespaces/         # Create fluxvale-staging, fluxvale-production, platform, monitoring
│   │   ├── fluxcd/           # FluxCD CLI and controllers installation
│   │   ├── fnox/             # fnox CLI + Bitwarden SM CLI, platform secrets
│   │   └── traefik/          # Traefik ingress controller (Helm)
│   └── group_vars/
│       └── all/
│           └── secrets.yml   # Ansible Vault (Bitwarden access token only)
├── opentofu/                 # OpenTofu configs (local dev only)
│   ├── modules/
│   │   └── kind/             # kind cluster module
│   └── local/                # Local dev environment
├── helm/                     # Helm values files
│   ├── traefik/
│   │   ├── values-kind.yaml    # NodePort for local dev
│   │   ├── values-cloud.yaml   # Production Traefik values (LoadBalancer)
│   │   └── values-baremetal.yaml # Bare-metal single-node (NodePort, non-root)
│   └── cert-manager/         # cert-manager Helm values + Cloudflare DNS-01 issuer
├── flux/                     # FluxCD GitOps configs
│   └── gotk-components.yaml
├── kubernetes/               # K8s manifest templates for customer apps
│   └── templates/
│       ├── deployment.yaml
│       ├── service.yaml
│       ├── ingress.yaml
│       ├── pvc.yaml
│       └── secret.yaml
└── docs/
    └── local-dns.md          # /etc/hosts setup for local development
```

---

## Bootstrap: Ansible

Ansible handles everything that happens *before* the cluster accepts workloads:

1. **SSH hardening** — key-only auth, disable root login, custom port
2. **Firewall (UFW)** — whitelist ports, deny everything else
3. **k3s install** — single-node with `--cluster-init` (etcd HA mode, ready for future server nodes)
4. **Platform Helm charts** — Traefik, cert-manager, CloudNativePG
5. **FluxCD bootstrap** — `flux bootstrap git` wires the cluster to this repo

**Why Ansible instead of OpenTofu:**

OpenTofu excels at cloud APIs (AWS, DigitalOcean) where resources are created via HTTP calls. Bare metal servers are already provisioned by the hosting provider (Netcup). What's left is OS-level configuration — SSH, firewall, package install, systemd services — which Ansible is purpose-built for. Terraforming a single existing server is overkill; `ansible-playbook -i inventory.yml` is the right tool.

**Multi-region by design:**

The `inventory.yml` is organized by region. Running the same playbook against `nuremberg`, `singapore`, or `us-east` produces identical clusters:

```yaml
all:
  children:
    nuremberg:
      hosts:
        nuremberg-01:
          ansible_host: 192.0.2.10
    singapore:
      hosts:
        singapore-01:
          ansible_host: 198.51.100.20
```

---

## Cluster Architecture: k3s

k3s runs in **etcd HA mode** (`--cluster-init`) even on a single node. This is a one-time flag that enables future server nodes to join without rebuilding the cluster. Vertical scaling (bigger Netcup server) comes first; horizontal scaling (adding server nodes) is a later option if a region needs HA.

```
Internet → Cloudflare (DNS, SSL, CDN, DDoS)
              │
              ▼
Netcup RS 2000 G12 (Nuremberg, DE)
├── Debian 13
├── k3s (single-node, etcd HA enabled)
│   ├── Traefik Ingress (bundled with k3s)
│   ├── cert-manager (Let's Encrypt TLS via DNS-01)
│   ├── CloudNativePG (PostgreSQL — FluxVale DB)
│   ├── Grafana Alloy agent (→ Grafana Cloud Free)
│   └── Customer app pods (isolated by namespace)
└── 8 dedicated EPYC cores, 16 GB DDR5 ECC, 512 GB NVMe
```

**Logical separation on a single server:**

Staging and production are namespaces, not separate clusters:

| Namespace | Purpose |
|-----------|---------|
| `fluxvale-staging` | Staging control plane (Phoenix API, test DB) |
| `fluxvale-production` | Production control plane (Phoenix API, prod DB) |
| `app-stg-<id>` | Staging customer pods (dogfood testing) |
| `app-<id>` | Production customer pods (real users) |
| `platform` | Traefik, cert-manager |
| `flux-system` | FluxCD controllers |

ResourceQuotas and NetworkPolicies keep staging from touching production. When revenue justifies it, production moves to a dedicated server with zero codebase changes — just update the Cluster record in the database.

---

## Environment Layout

### Local (`opentofu/local/`)

A kind cluster managed by OpenTofu for local development only:

```hcl
module "cluster" {
  source             = "../../modules/kind"
  cluster_name       = "fluxvale-dev"
  node_count         = 1
  http_port          = 80
  https_port         = 443
  kubernetes_version = "v1.31.0"
}
```

The control plane (Phoenix API) runs natively via `mix phx.server` in dev. The kind cluster hosts customer app pods for integration testing.

### Staging / Production (Netcup server)

A single physical server. The distinction is logical (namespaces), not physical. FluxVale's `Cluster` resource tracks which environment a namespace group belongs to.

---

## Ingress Architecture

### Local (kind)

```
HTTP:  Browser (:80)  ──► kind extra_port_mapping ──► NodePort :32080 ──► Traefik ──► Service ──► Pod
HTTPS: Browser (:443) ──► kind extra_port_mapping ──► NodePort :32443 ──► Traefik ──► Service ──► Pod
```

kind does not support `LoadBalancer` services, so Traefik uses `NodePort`. The kind config maps host ports to the NodePort values.

### Production (Netcup)

```
Browser ──► Cloudflare ──► Netcup server (:80/:443) ──► Traefik (hostNetwork or NodePort) ──► Pod
```

There is no cloud load balancer. Traefik binds directly to the host network or uses NodePort with Cloudflare pointing A records to the server's IP. TLS termination at the edge is handled by Cloudflare; origin traffic can use Cloudflare Origin CA certificates or Let's Encrypt via cert-manager.

---

## GitOps: FluxCD

FluxCD is installed during Ansible bootstrap and watches this repository for changes.

**Bootstrap command (run once per region):**

```bash
flux bootstrap git \
  --url=ssh://git@github.com/FluxVale/fluxvale.git \
  --branch=main \
  --path=infra/flux/nuremberg \
  --components=source-controller,kustomize-controller,helm-controller,notification-controller,image-reflector-controller,image-automation-controller
```

**Repository layout for multi-region:**

```
infra/flux/
├── nuremberg/          # Synced by the Nuremberg cluster
│   ├── platform/       # Platform services (Traefik, cert-manager, CloudNativePG)
│   └── apps/           # FluxVale control plane + customer app configs
├── singapore/          # Future region
│   ├── platform/
│   └── apps/
└── us-east/            # Future region
    ├── platform/
    └── apps/
```

Each region's FluxCD instance syncs only its own path. Adding a new region = duplicate the directory, adjust for region-specific values (e.g., cert-manager issuer), and bootstrap a new cluster.

---

## TLS & Certificates

cert-manager handles TLS for origin-facing services (Traefik, Phoenix API) using Let's Encrypt.

**DNS-01 challenge via Cloudflare:**

HTTP-01 is unreliable when the server sits behind Cloudflare's proxy. DNS-01 uses a Cloudflare API token to create the `_acme-challenge` TXT record automatically. The token is stored in Bitwarden Secrets Manager and retrieved via fnox during Ansible bootstrap, then mounted as a K8s secret for cert-manager.

**Issuers:**

- `letsencrypt-staging` — for testing (higher rate limits, untrusted certs)
- `letsencrypt-production` — live certificates

---

## Cloudflare Edge Layer

Cloudflare sits in front of the Netcup server. Everything below is free or at-cost.

| Service | Cost | Use Case |
|---------|------|----------|
| DNS | Free | `fluxvale.com`, `*.fluxvale.app` |
| CDN + Universal SSL | Free | Cache static assets, automatic HTTPS |
| DDoS Protection | Free | Critical for a hosting platform |
| WAF (basic) | Free | Firewall rules for control plane |
| Email (Neo Mail) | $0 | `terence@fluxvale.com` — MX records in Cloudflare DNS |
| R2 | Free tier (10 GB) | Customer app backups, zero egress |
| Pages | Free | Docs, status page |
| Tunnels | Free | Secure access to staging/admin |

---

## Local Development

Local development uses the same kind-based cluster that was set up in Ticket 1.0. See [Local Development Cluster](local-development.md) for the full guide.

```bash
# Create the cluster (~60 seconds)
make dev-cluster

# Verify
export KUBECONFIG=.kube/fluxvale-dev-kubeconfig.yaml
kubectl get nodes
kubectl get pods -A

# Tear down
make destroy-cluster
```

FluxCD and cert-manager are **not** installed in local dev. The kind cluster only hosts customer app pods for testing; the control plane runs natively via `mix phx.server`.

---

## CI Pipeline

Infrastructure changes are validated by `.github/workflows/infra-ci.yml`. Three lint jobs run independently based on which files changed:

| Job | Triggers |
|-----|----------|
| `lint-opentofu` | `**/*.tf`, `**/*.tfvars`, `mise.toml` |
| `lint-helm` | `infra/helm/**`, `mise.toml` |
| `lint-k8s` | `infra/kubernetes/templates/**`, `mise.toml` |

Change detection uses `dorny/paths-filter` in `.github/workflows/ci.yml`, so only the relevant lint jobs run for a given change.

### OpenTofu Validation

Runs `tofu fmt -check` on every `.tf` file, then `tofu init -backend=false && tofu validate` in each directory that contains `.tf` files. This validates the local kind module only — cloud skeletons are not actively used.

### Helm Validation

Pulls the upstream chart (`helm pull --untar`) and runs `helm lint` with project values files. This catches schema errors like invalid properties or misconfigured values.

### K8s Validation

Uses `yq` to verify YAML syntax on the template files. Full schema validation with kubeconform isn't possible because the templates contain `{{PLACEHOLDER}}` syntax that isn't valid K8s resource JSON Schema.

---

## Tool Version Management

All infrastructure CLI tools are pinned in `mise.toml` at the repo root:

```
opentofu 1.9.1   # Local kind cluster only
kubectl  1.31.0
kind     0.26.0
helm     3.17.0
flux2    2.5.1
python   3.13    # Ansible dependency
```

CI uses `jdx/mise-action@v2` to install exact versions. Local developers should use mise with the same `mise.toml` file.

> **Ansible** is not yet in `mise.toml`. It will be added when the Ansible playbook implementation begins.

---

## Security Considerations

- **Bitwarden Secrets Manager + fnox for platform secrets** — Infrastructure secrets (Cloudflare API tokens, Phoenix keys, database URLs) are stored in Bitwarden Secrets Manager (EU server) and retrieved via the fnox CLI during Ansible bootstrap and Phoenix runtime. The only secret in Ansible Vault is the Bitwarden machine account access token.
- **fnox.toml references only** — `infra/secrets/fnox.toml` contains references to Bitwarden secrets, never plaintext values
- **EU server configuration** — `BWS_SERVER_URL=https://vault.bitwarden.eu` is exported in `/etc/default/bws` for EU Bitwarden accounts
- **Token rotation** — See `docs/infra/rotate-bitwarden-token.md` for the process to rotate exposed or expired tokens
- **No cloud provider credentials in git** — There are no cloud APIs to provision; the only secret is the Netcup panel password (stored in a password manager, not in the repo)
- **Kubeconfig files are gitignored** — `.kube/` and `*kubeconfig*` patterns in `infra/.gitignore`
- **SSH key-only auth on servers** — Password auth disabled by Ansible bootstrap
- **UFW firewall** — Default deny, whitelist only required ports (22, 80, 443, k3s ports)
- **Local cluster uses root** — `podSecurityContext: runAsUser: 0` in `values-kind.yaml` is acceptable for local dev only; production configs drop all capabilities
- **TLS** — cert-manager + Let's Encrypt for origin certificates; Cloudflare handles edge TLS

---

## Future Work

These items are out of scope for the current provisioning effort but planned:

- **Ansible playbook implementation** — The `infra/ansible/` directory and playbooks are the next deliverable
- **Multi-region expansion** — Add `singapore`, `us-east`, etc. to `inventory.yml` and `infra/flux/`
- **FluxCD Image Automation** — `ImagePolicy` + `ImageUpdateAutomation` for tag-based deployments
- **Monitoring stack** — Prometheus + Grafana (or Grafana Cloud Pro when free tier limits are hit)
- **K8s schema validation** — Validate rendered templates with kubeconform once the Deployer exists
- **Cloud skeleton cleanup** — Remove unused `clusters/control-plane/*`, `clusters/customer-apps/{staging,production}`, and `modules/k8s-cluster/` when the bare metal architecture is fully operational
