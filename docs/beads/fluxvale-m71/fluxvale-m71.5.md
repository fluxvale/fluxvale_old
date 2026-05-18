# beads Task: m71.5 — k3s Single-Node Server

## Goal
Create an Ansible role (`infra/ansible/roles/k3s/`) that installs k3s as a single-node server with `--cluster-init` on the Netcup RS 2000 G12, ensures the service starts successfully, and saves the kubeconfig to a predictable path.

## Context
This is Task 2.2a of the Server Provisioning epic (m71). It follows all base hardening tasks (SSH m71.4, prerequisites m71.1, UFW m71.2, fail2ban m71.3) and is the first infrastructure task that actually installs Kubernetes. Using `--cluster-init` initializes the embedded etcd datastore, making it possible to add additional server nodes later without rebuilding the cluster.

Key considerations:
- k3s must be installed after prerequisites (swap disabled, kernel modules loaded, sysctl set) and after firewall rules are in place (UFW allows 80/443, which Traefik will later bind).
- The server has 16 GB RAM and 6 cores (Netcup RS 2000 G12), so a single-node cluster with logical namespace separation is appropriate for the MVP.
- We need to ensure kubeconfig is available for subsequent tasks (m71.7 kubeconfig retrieval, m71.8 FluxCD installation).

## Decisions

- **Separate role**: Create `infra/ansible/roles/k3s/` following the pattern of m71.1–m71.4. This role handles installation, service readiness, and kubeconfig placement.
- **Official install script**: Use the k3s install script (`https://get.k3s.io`) via `ansible.builtin.command` with `curl`. This is the upstream-recommended method and handles systemd service setup automatically.
- **Pinned version**: `INSTALL_K3S_VERSION=v1.36.0+k3s1` — pins to the latest stable release for reproducibility and avoids surprise upgrades on re-run.
- **Single-node with `--cluster-init`**: Pass `INSTALL_K3S_EXEC="server --cluster-init --disable traefik"`:
  - `--cluster-init` initializes etcd, future-proofing for HA expansion.
  - `--disable traefik` prevents k3s from installing its default Traefik, since we will install Traefik via Helm in m71.10 for more control over configuration.
- **Kubeconfig path**: Symlink `/etc/rancher/k3s/k3s.yaml` to `/root/.kube/config` so kubectl works without `--kubeconfig` for the root user (which Ansible uses). This is the predictable path referenced in the acceptance criteria.
- **Idempotency**: Check if `/usr/local/bin/k3s` already exists with the pinned version before running the install script. Use `systemctl is-active k3s` to verify service state.
- **No agent nodes**: This is a single-node server; there are no separate agent nodes to join. All workloads run on the server node itself.

## References
- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.1` (k3s prerequisites), `fluxvale-m71.2` (UFW), `fluxvale-m71.3` (fail2ban), `fluxvale-m71.4` (SSH hardening)
- Blocks: `fluxvale-m71.6` (namespace scaffolding), `fluxvale-m71.7` (kubeconfig retrieval), `fluxvale-m71.8` (FluxCD operator), `fluxvale-jfr` (Grafana Alloy)
- k3s install docs: https://docs.k3s.io/quick-start
- k3s HA with etcd: https://docs.k3s.io/datastore/ha-embedded

## Validation

Executed on live Netcup server (159.195.151.119):

- **First run:** `changed=3` (k3s install, .kube dir creation, kubeconfig symlink), `failed=0`
- **Second run (idempotency):** `changed=0`, `failed=0` — k3s install skipped because version `v1.36.0+k3s1` already matches
- **Node status:**
  ```
  NAME                   STATUS   ROLES                VERSION
  v2202605356666457747   Ready    control-plane,etcd   v1.36.0+k3s1
  ```
- **Service status:** `systemctl is-active k3s` → `active`
- **Kubeconfig:**
  - `/etc/rancher/k3s/k3s.yaml` exists (`-rw-------` root-only)
  - `/root/.kube/config` → symlink to `/etc/rancher/k3s/k3s.yaml`
  - `kubectl version` works without `--kubeconfig` flag for root user
- **No failed services:** `systemctl --failed` shows 0

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-18
- **Closed at:** 2026-05-18
- **Merged via:** (pending — PR to be created by quality gate)
- **Outcome:** Created `infra/ansible/roles/k3s/` with idempotent installation of k3s v1.36.0+k3s1 with `--cluster-init` and `--disable traefik`. Validated live on Netcup server — node Ready, kubeconfig symlinked.
