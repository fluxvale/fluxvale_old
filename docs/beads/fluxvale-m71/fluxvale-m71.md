# Server Provisioning (Ticket 2.0) — Implementation Plan

**Date**: May 9, 2026
**Status**: Planning
**Goal**: Automate the provisioning of the Netcup RS 2000 G12 server — from bare Debian 13 to three fully operational k3s clusters running FluxVale.

**Reference**: `.agent_notes/docs/03_infrastructure_cost_and_pricing.md` — infrastructure strategy and costs.

---

## Overview

Provision a single Netcup root server with:
1. Hardened Debian 13 (SSH, firewall, fail2ban)
2. Three isolated k3s clusters (production, staging, customer workloads)
3. Platform services per cluster (cert-manager, CloudNativePG, Grafana Alloy where applicable)
4. FluxVale deployment (Phoenix API + React frontend on prod and staging)
5. DNS + TLS (Cloudflare DNS → server, Let's Encrypt certs via cert-manager)

The entire process should be **reproducible** — if the server dies, we can stand up a replacement by running the provisioning tooling against a fresh Netcup server.

**Three-cluster architecture by design**: The platform runs three independent k3s instances on each server:
- **k3s-prod** — Phoenix API, React frontend, platform services, and Traefik ingress (:80/:443)
- **k3s-staging** — Staging versions of Phoenix + React, isolated platform services (:8080/:8443)
- **k3s-customer** — Customer app pods only, managed imperatively by the Phoenix API via K8s client

**Multi-region by design**: Each region runs the same three-cluster pattern. Adding Singapore or US East later is a new inventory group and three `k3s` installations.

---

## Architecture

```
Internet → Cloudflare (DNS, DDoS, SSL)
              │
              ▼
      Netcup Server (Nuremberg, DE)
      ┌─────────────────────────────────────────────┐
      │  Debian 13                                    │
      │  ├── UFW (22, 80, 443, 8080, 8443)           │
      │  ├── fail2ban                                 │
      │  │                                            │
      │  ├── k3s-prod (port 6443)                    │
      │  │   ├── Traefik (ingress :80/:443)           │
      │  │   ├── cert-manager (Let's Encrypt)        │
      │  │   ├── CloudNativePG (PostgreSQL)           │
      │  │   ├── Grafana Alloy (→ Grafana Cloud)      │
      │  │   ├── FluxCD (GitOps operator)             │
      │  │   └── FluxVale (Phoenix + React)           │
      │  │                                            │
      │  ├── k3s-staging (port 6444)                 │
      │  │   ├── Traefik (ingress :8080/:8443)        │
      │  │   ├── cert-manager                         │
      │  │   ├── CloudNativePG                        │
      │  │   ├── FluxCD                               │
      │  │   └── FluxVale (staging)                   │
      │  │                                            │
      │  └── k3s-customer (port 6445)               │
      │      └── Customer app pods only              │
      │         (managed by Phoenix API)             │
      └─────────────────────────────────────────────┘
```

### Resource Notes

The current server (RS 2000 G12, 16 GB RAM) runs all three clusters. This is a **starting point**, not an architectural constraint. Vertical scaling to RS 4000 G12 or RS 8000 G12 happens when revenue supports it — the three-cluster design does not change, only the headroom increases.

### Ports

| Port | Service | Source | Notes |
|------|---------|--------|-------|
| 22 | SSH | Public | Cloudflare or direct |
| 80 | HTTP → Traefik (prod) | Public | Cloudflare proxied |
| 443 | HTTPS → Traefik (prod) | Public | Cloudflare proxied |
| 8080 | HTTP → Traefik (staging) | Public | Alt port for staging |
| 8443 | HTTPS → Traefik (staging) | Public | Alt port for staging |
| 6443 | k3s-prod API | Localhost | Prod cluster control plane |
| 6444 | k3s-staging API | Localhost | Staging cluster control plane |
| 6445 | k3s-customer API | Localhost | Customer cluster control plane |

---

## Automation Approach: Ansible + FluxCD

**Ansible** for the server and cluster bootstrap layer:
- **Idempotent** — run repeatedly without side effects
- **Multi-server ready** — same playbooks work when adding a second Netcup node
- **Self-documenting** — playbook structure IS the documentation
- **No agent required** — just SSH access

**FluxCD** for the application deployment layer on **prod and staging only**:
- **GitOps-native** — app state lives in Git, not in Ansible templates
- **Multi-region ready** — bootstrap once per cluster, Flux watches the same repo
- **Already in toolchain** — `flux2` in `mise.toml`

**Customer cluster** is managed imperatively by the Phoenix API via the K8s client library, not by FluxCD. Customer pods are created/updated/destroyed through the API, not through Git commits.

### Directory Structure

```
infra/
├── ansible/                         # NEW: Server provisioning (Ansible)
│   ├── inventory.yml                # Server IPs, SSH config, grouped by region
│   ├── group_vars/
│   │   └── production/
│   │       ├── vars.yml             # Non-sensitive variables
│   │       └── vault.yml            # Encrypted secrets (ansible-vault)
│   ├── playbook.yml                 # Main playbook (includes all roles)
│   └── roles/
│       ├── base/                    # System updates, packages, SSH hardening
│       ├── firewall/                # UFW rules
│       ├── k3s/                     # k3s installation and config (multi-instance)
│       ├── helm-charts/             # Platform Helm releases (Traefik, cert-manager)
│       ├── cloudnative-pg/          # CloudNativePG operator + cluster
│       ├── monitoring/              # Grafana Alloy agent
│       └── fluxcd/                  # FluxCD operator bootstrap
├── helm/                            # EXISTING: Helm values files
│   ├── traefik/
│   │   ├── values-cloud.yaml        # Production Traefik values
│   │   └── values-staging.yaml      # Staging Traefik values (alt ports)
│   └── cert-manager/
│       └── values.yaml
├── flux/                            # EXISTING: FluxCD GitOps configs
│   ├── nuremberg/
│   │   ├── prod/
│   │   │   ├── platform/            # Traefik, cert-manager, CNPG
│   │   │   └── apps/                # FluxVale app manifests
│   │   ├── staging/
│   │   │   ├── platform/
│   │   │   └── apps/
│   │   └── base/                    # Shared base manifests
│   └── singapore/                   # Future region
├── kubernetes/                      # K8s manifest templates for customer apps
│   └── templates/
│       ├── deployment.yaml
│       ├── service.yaml
│       ├── ingress.yaml
│       ├── pvc.yaml
│       └── secret.yaml
└── ...
```

Add `ansible` to `mise.toml` for tool version management.

---

## Tickets / Tasks

### Task 2.1: Base System Setup

**Goal**: Hardened Debian 13 server ready for k3s.

**Ansible role: `base`**

- [ ] System update (`apt update && apt upgrade`)
- [ ] Install base packages: `curl`, `wget`, `git`, `htop`, `jq`, `yq`, `nfs-common`, `socat`, `conntrack`, `ebtables`, `ethtool` (k3s prerequisites)
- [ ] Disable swap (required for k3s: `swapoff -a`, remove swap from `/etc/fstab`)
- [ ] Load required kernel modules: `br_netfilter`, `overlay`, `nf_conntrack`
- [ ] Set sysctl params: `net.bridge.bridge-nf-call-iptables=1`, `net.ipv4.ip_forward=1`
- [ ] Configure timezone to UTC
- [ ] Set hostname to `fluxvale-prod-1` (or configurable)
- [ ] SSH hardening:
  - [ ] Disable password authentication (`PasswordAuthentication no`)
  - [ ] Disable root password login (key-only, already done manually)
  - [ ] Set `PermitRootLogin prohibit-password`
  - [ ] Disable `ChallengeResponseAuthentication`
- [ ] Install and configure fail2ban (ban after 5 failed SSH attempts)

**Ansible role: `firewall`**

- [ ] Install UFW
- [ ] Default deny incoming, allow outgoing
- [ ] Allow SSH (port 22)
- [ ] Allow HTTP (port 80)
- [ ] Allow HTTPS (port 443)
- [ ] Allow staging HTTP (port 8080)
- [ ] Allow staging HTTPS (port 8443)
- [ ] Allow k3s API ports (6443, 6444, 6445) — localhost only
- [ ] Enable firewall

**Acceptance criteria:**
- [ ] `ssh root@<server>` works with key auth only
- [ ] `ufw status` shows correct rules
- [ ] `fail2ban-client status sshd` shows active jail
- [ ] `swap` command shows no active swap

---

### Task 2.2: k3s Installation (Three Clusters)

**Goal**: Three independent k3s clusters installed on the same server, each with unique data directories, API ports, and kubeconfig files.

**Ansible role: `k3s`**

For each cluster (`prod`, `staging`, `customer`):

- [ ] Install k3s with instance-specific configuration:
  ```bash
  # Prod cluster
  curl -sfL https://get.k3s.io | sh -s - server \
    --data-dir /var/lib/rancher/k3s-prod \
    --write-kubeconfig-mode 644 \
    --tls-san <server-public-ip> \
    --tls-san fluxvale.com \
    --disable traefik \
    --cluster-init \
    --kube-apiserver-arg enable-bootstrap-token-auth=true \
    --https-listen-port 6443

  # Staging cluster
  curl -sfL https://get.k3s.io | sh -s - server \
    --data-dir /var/lib/rancher/k3s-staging \
    --write-kubeconfig-mode 644 \
    --disable traefik \
    --cluster-init \
    --https-listen-port 6444

  # Customer cluster
  curl -sfL https://get.k3s.io | sh -s - server \
    --data-dir /var/lib/rancher/k3s-customer \
    --write-kubeconfig-mode 644 \
    --disable traefik \
    --https-listen-port 6445
  ```
- [ ] Wait for all k3s instances to be ready
- [ ] Copy kubeconfigs from server to local machine, replacing `127.0.0.1` with server public IP
  - `.kube/fluxvale-prod-kubeconfig.yaml` (gitignored)
  - `.kube/fluxvale-staging-kubeconfig.yaml` (gitignored)
  - `.kube/fluxvale-customer-kubeconfig.yaml` (gitignored)
- [ ] Verify: `kubectl get nodes` for each kubeconfig shows the node as Ready

**k3s configuration template (`k3s-config.yaml.j2`):**

```yaml
# Per-instance config
write-kubeconfig-mode: "0644"
tls-san:
  - "{{ ansible_host }}"
  - "fluxvale.com"
  - "*.fluxvale.app"
disable:
  - traefik
cluster-init: true
https-listen-port: "{{ k3s_api_port }}"
data-dir: "{{ k3s_data_dir }}"
kube-apiserver-arg:
  - "enable-bootstrap-token-auth=true"
```

**Why three clusters**: True isolation between production, staging, and customer workloads. A staging deploy cannot affect prod. A compromised customer container cannot reach the Phoenix API or platform database. When we scale to a larger server, the architecture stays identical — only resource headroom increases.

**Acceptance criteria:**
- [ ] `kubectl get nodes` for all three kubeconfigs shows 1 node Ready
- [ ] Kubeconfigs work from local machine
- [ ] `kubectl get pods -A` for each cluster shows only k3s system pods
- [ ] No port conflicts between clusters

---

### Task 2.3: FluxCD Bootstrap (GitOps)

**Goal**: FluxCD operator installed on **prod and staging** clusters, watching the Git repo for cluster-specific configurations. Customer cluster is managed imperatively by Phoenix.

**Ansible role: `fluxcd`**

- [ ] Install FluxCD CLI locally (`mise` already has `flux2`)
- [ ] Bootstrap FluxCD on k3s-prod:
  ```bash
  flux bootstrap git \
    --url=ssh://git@github.com/FluxVale/fluxvale.git \
    --branch=main \
    --path=infra/flux/nuremberg/prod \
    --private-key-file=<path-to-deploy-key>
  ```
- [ ] Bootstrap FluxCD on k3s-staging:
  ```bash
  flux bootstrap git \
    --url=ssh://git@github.com/FluxVale/fluxvale.git \
    --branch=main \
    --path=infra/flux/nuremberg/staging \
    --private-key-file=<path-to-deploy-key>
  ```
- [ ] Verify: `flux check` for both clusters shows all controllers healthy

**Bootstrap path strategy per region:**

```
infra/flux/
├── nuremberg/
│   ├── prod/
│   │   ├── platform/         # Traefik, cert-manager, CNPG for prod
│   │   └── apps/             # FluxVale app deployment for prod
│   ├── staging/
│   │   ├── platform/         # Traefik, cert-manager, CNPG for staging
│   │   └── apps/             # FluxVale app deployment for staging
│   └── base/                 # Shared base manifests
└── singapore/                # Future region (same structure)
```

**Acceptance criteria:**
- [ ] `flux check` returns all controllers healthy for prod and staging
- [ ] `flux get kustomizations` shows root kustomizations as Ready for both
- [ ] Git repository is connected and Flux can read from it

---

### Task 2.4: Traefik Ingress (Helm)

**Goal**: Traefik installed via Helm on **prod and staging** clusters with appropriate values.

**Ansible role: `helm-charts`**

- [ ] Add Traefik Helm repo
- [ ] Install Traefik on k3s-prod with `infra/helm/traefik/values-cloud.yaml`
  - `service.type: NodePort` or `deployment.hostNetwork: true`
  - Ingress on standard ports :80/:443
- [ ] Install Traefik on k3s-staging with `infra/helm/traefik/values-staging.yaml`
  - `service.type: NodePort`
  - Ingress on alt ports :8080/:8443
- [ ] Verify: `curl http://<server-ip>` (prod) and `curl http://<server-ip>:8080` (staging) return Traefik 404

**Acceptance criteria:**
- [ ] `curl http://<server-ip>` returns 404 (prod Traefik)
- [ ] `curl http://<server-ip>:8080` returns 404 (staging Traefik)
- [ ] Traefik dashboard accessible via port-forward on both clusters

---

### Task 2.5: cert-manager (Helm)

**Goal**: Automatic TLS certificates via Let's Encrypt + Cloudflare DNS challenge on **prod and staging**.

**Ansible role: `helm-charts`**

- [ ] Install cert-manager via Helm on both prod and staging clusters
- [ ] Create Cloudflare API token secret on both clusters
- [ ] Create ClusterIssuers:
  - `letsencrypt-prod` — production issuer
  - `letsencrypt-staging` — staging issuer (for testing)
- [ ] Use DNS-01 challenge via Cloudflare

**Acceptance criteria:**
- [ ] `kubectl get clusterissuers` on both clusters shows issuers as Ready
- [ ] Can create a test Certificate resource and it gets issued

---

### Task 2.6: CloudNativePG (Helm)

**Goal**: PostgreSQL operator running on **prod and staging**, ready to provision databases.

**Ansible role: `cloudnative-pg`**

- [ ] Add CloudNativePG Helm repo and install operator on both clusters
- [ ] Create a `Cluster` resource on each:
  - 1 instance (single node, no HA yet)
  - Storage: 10 GiB from local NVMe (k3s local-path provisioner)
  - Database names: `fluxvale_prod`, `fluxvale_staging`
  - Automated backups to Cloudflare R2 — deferred to later ticket
- [ ] Verify: `kubectl get clusters -n fluxvale-system` shows PG clusters as Ready

**Acceptance criteria:**
- [ ] PostgreSQL clusters running and healthy on both prod and staging
- [ ] Can connect to databases from within each cluster
- [ ] k3s `local-path` storage class available

---

### Task 2.7: Grafana Alloy (Monitoring)

**Goal**: Metrics and logs shipped to Grafana Cloud Free tier from **all three clusters**.

**Ansible role: `monitoring`**

- [ ] Install Grafana Alloy on all three clusters via Helm or DaemonSet
- [ ] Configure Alloy to ship:
  - K8s node metrics (CPU, RAM, disk, network)
  - K8s container metrics (cAdvisor)
  - K8s logs
- [ ] Point to Grafana Cloud endpoint
- [ ] Store Grafana Cloud credentials as K8s Secret

**Acceptance criteria:**
- [ ] Grafana Cloud dashboard shows metrics from all three clusters
- [ ] Logs are flowing to Grafana Cloud Loki

---

### Task 2.8: DNS Configuration (Cloudflare)

**Goal**: Cloudflare DNS pointing to the Netcup server.

**Prerequisite**: Domains (`fluxvale.com`, `fluxvale.app`) registered at **Namecheap**. Change nameservers to Cloudflare's pair.

**Step 1 — Namecheap**
- [ ] Change nameservers to Cloudflare's pair

**Step 2 — Cloudflare dashboard**
- [ ] Add both domains to Cloudflare
- [ ] Create A record: `fluxvale.com` → server public IP (proxied)
- [ ] Create A record: `app.fluxvale.com` → server public IP (proxied)
- [ ] Create A record: `staging.fluxvale.com` → server public IP (proxied) — points to staging Traefik
- [ ] Create wildcard CNAME: `*.fluxvale.app` → `fluxvale.app` (or A record to server IP)
- [ ] Create MX records for Neo Mail
- [ ] Cloudflare SSL mode: Full (strict)

**Acceptance criteria:**
- [ ] `dig fluxvale.com` resolves to Cloudflare IPs
- [ ] `curl https://fluxvale.com` reaches the server through Cloudflare
- [ ] `curl https://staging.fluxvale.com` reaches staging

---

### Task 2.9: FluxVale Deployment (GitOps)

**Goal**: Phoenix API and React frontend running on **prod and staging**, deployed via FluxCD. Customer pods run on the customer cluster, managed by Phoenix API.

**This is the final step** — requires Docker images to be built and pushed first.

**Docker image builds (CI/CD, separate from provisioning):**

- [ ] Build and push Docker images (multi-stage) to GHCR:
  - `fluxvale-platform` (Phoenix API, Elixir/OTP release)
  - `fluxvale-web` (React SPA, nginx serve)
- [ ] GitHub Actions workflow for image builds on merge to `main`

**GitOps deployment (managed by FluxCD, not Ansible):**

- [ ] Create K8s manifests in `infra/flux/nuremberg/prod/apps/` and `staging/apps/`:
  - `namespace.yaml`
  - `deployment-platform.yaml`
  - `deployment-web.yaml`
  - `service-platform.yaml`
  - `service-web.yaml`
  - `ingressroute.yaml`
  - `secrets.yaml`
- [ ] Commit manifests to Git — FluxCD automatically reconciles

**K8s client update for customer cluster:**

- [ ] Update `FluxVale.Clients.K8s.Client` to connect to the customer-apps cluster
- [ ] Phoenix API creates/updates/destroys customer pods on k3s-customer via K8s client
- [ ] Store customer cluster kubeconfig as K8s Secret in prod cluster (or env var)

**Adding a new region (e.g., Singapore):**

1. Run Ansible playbook against the new server (same playbook, different inventory group)
2. `flux bootstrap git --path=infra/flux/singapore/prod/`
3. `flux bootstrap git --path=infra/flux/singapore/staging/`
4. Copy manifests, adjust domain names, commit — FluxCD deploys automatically

**Acceptance criteria:**
- [ ] `kubectl get pods -n fluxvale-prod` shows all pods Running on prod cluster
- [ ] `https://fluxvale.com` loads the React frontend
- [ ] `https://fluxvale.com/api/...` reaches the Phoenix API
- [ ] `https://staging.fluxvale.com` loads the staging frontend
- [ ] Customer pods can be created via API and appear on k3s-customer
- [ ] Database connections work on both clusters

---

## Dependency Graph

```
Task 2.1 (base system + firewall)
    │
    ▼
Task 2.2 (k3s install — three clusters)
    │
    ▼
Task 2.3 (FluxCD bootstrap — prod + staging)
    │
    ├─────────────────┬─────────────────┐
    ▼                 ▼                 ▼
Task 2.4 (Traefik)   Task 2.5 (cert-manager)   Task 2.6 (CloudNativePG)
    │                 │                          │
    └────────┬────────┘                          │
             ▼                                   │
      Task 2.8 (DNS)                             │
             │                                   │
             ▼                                   ▼
      Task 2.9 (FluxVale deployment) ────────────┘
              │
              ▼
      Task 2.7 (Grafana Alloy) ← can run anytime after k3s
```

Tasks 2.4, 2.5, 2.6 can run in parallel after FluxCD is bootstrapped.
Task 2.7 (monitoring) can be installed anytime after k3s — it's not blocking anything.
Task 2.9 (app deployment) depends on Traefik, cert-manager, CloudNativePG, and DNS.

---

## Configuration & Secrets

### Secrets Required

| Secret | Where Stored | How |
|--------|-------------|-----|
| Cloudflare API token | K8s Secret (prod + staging) | Ansible vault or manual |
| Grafana Cloud credentials | K8s Secret (all clusters) | Ansible vault or manual |
| PostgreSQL password | K8s Secret | Auto-generated by CloudNativePG |
| FluxVale session secret | K8s Secret (prod + staging) | Ansible vault or manual |
| GHCR pull credentials | K8s Secret (prod + staging) | If using private images |
| Git deploy key (FluxCD) | K8s Secret (flux-system ns) | Generated during `flux bootstrap` |
| Customer cluster kubeconfig | K8s Secret in prod cluster | Generated during k3s install |

### Secrets Management Strategy

For the MVP, use **Ansible Vault** for encrypting secrets at rest in the repo. This is simpler than a secrets manager for a solo operator.

```
infra/ansible/
├── group_vars/
│   └── production/
│       ├── vars.yml              # Non-sensitive variables
│       └── vault.yml             # Encrypted secrets (ansible-vault)
```

---

## Out of Scope (Deferred)

| Item | Deferred to | Reason |
|------|-------------|--------|
| Automated backups (CloudNativePG → R2) | Task 2.6+ | Need Cloudflare R2 setup first |
| CI/CD Docker image builds | Task 2.9+ | GitHub Actions workflow, separate from provisioning |
| Multi-node k3s per cluster | Future | Single server for MVP; `--cluster-init` makes adding nodes easy later |
| Netcup Cloud vLAN | Future | Only needed for multi-node within a region |
| k3s upgrades | Ongoing | Manual `k3s-upgrade` or automated via Ansible |
| SSL certificate renewal | Automatic | cert-manager handles renewal automatically |
| Image update automation | Future | FluxCD image-automation-controller |

---

## Validation Checklist

After all tasks complete, verify the full stack:

```bash
# 1. Server health
ssh root@<server> "uptime && free -h && df -h"

# 2. All three k3s clusters
for ctx in prod staging customer; do
  echo "=== $ctx ==="
  KUBECONFIG=.kube/fluxvale-${ctx}-kubeconfig.yaml kubectl get nodes
done

# 3. FluxCD (prod + staging)
for ctx in prod staging; do
  echo "=== Flux $ctx ==="
  KUBECONFIG=.kube/fluxvale-${ctx}-kubeconfig.yaml flux check
done

# 4. Traefik ingress
curl -I http://<server-ip>        # prod
curl -I http://<server-ip>:8080   # staging

# 5. cert-manager
for ctx in prod staging; do
  KUBECONFIG=.kube/fluxvale-${ctx}-kubeconfig.yaml kubectl get clusterissuers
done

# 6. PostgreSQL
for ctx in prod staging; do
  KUBECONFIG=.kube/fluxvale-${ctx}-kubeconfig.yaml kubectl get clusters -n fluxvale-system
done

# 7. FluxVale
KUBECONFIG=.kube/fluxvale-prod-kubeconfig.yaml kubectl get pods -n fluxvale-prod
KUBECONFIG=.kube/fluxvale-staging-kubeconfig.yaml kubectl get pods -n fluxvale-staging
curl https://fluxvale.com/api/health
curl https://staging.fluxvale.com/api/health

# 8. Customer cluster
curl -X POST https://fluxvale.com/api/pods -d '{...}'  # create a pod
KUBECONFIG=.kube/fluxvale-customer-kubeconfig.yaml kubectl get pods -n <pod-namespace>

# 9. Monitoring
# Check Grafana Cloud dashboard for metrics from all three clusters

# 10. DNS + TLS
curl -vI https://fluxvale.com
curl -vI https://staging.fluxvale.com
```
