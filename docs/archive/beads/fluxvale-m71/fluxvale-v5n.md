# Task 2.2: k3s Installation

**Beads ID:** `fluxvale-v5n`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Three independent k3s clusters installed on the same server, each with unique data directories, API ports, and kubeconfig files.

## Ansible Role: `k3s`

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
- [ ] Copy kubeconfigs from server to local machine, replacing `127.0.0.1` with server public IP:
  - `.kube/fluxvale-prod-kubeconfig.yaml` (gitignored)
  - `.kube/fluxvale-staging-kubeconfig.yaml` (gitignored)
  - `.kube/fluxvale-customer-kubeconfig.yaml` (gitignored)
- [ ] Verify: `kubectl get nodes` for each kubeconfig shows the node as Ready

### k3s Configuration Template (`k3s-config.yaml.j2`)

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

**Why three clusters:** True isolation between production, staging, and customer workloads. A staging deploy cannot affect prod. A compromised customer container cannot reach the Phoenix API or platform database.

## Acceptance Criteria

- [ ] `kubectl get nodes` for all three kubeconfigs shows 1 node Ready
- [ ] Kubeconfigs work from local machine
- [ ] `kubectl get pods -A` for each cluster shows only k3s system pods
- [ ] No port conflicts between clusters
