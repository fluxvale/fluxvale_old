# beads Task: m71.12 — cert-manager Helm

## Goal

Create an Ansible role (`infra/ansible/roles/cert_manager/`) that installs the cert-manager operator via Helm on the k3s cluster in the `platform` namespace, configured for a bare-metal single-node environment.

## Context

This is Task 2.5a of the Server Provisioning epic (m71). It follows Traefik installation (m71.10, m71.11) and precedes the Let's Encrypt ClusterIssuer configuration (m71.13). cert-manager must be running before we can issue TLS certificates for IngressRoutes or the FluxVale application.

Key considerations:
- k3s is installed and running (m71.5). kubeconfig is at `/root/.kube/config`.
- Helm CLI v3.17.2 was installed by the `traefik` role (m71.10) and is available on the server.
- The `platform` namespace already exists (created by the `namespaces` role in m71.5).
- This is a bare-metal single-node cluster (Netcup RS 2000 G12, 16 GB RAM), so resource limits should be sensible.
- Existing Helm values exist at `infra/helm/cert-manager/values.yaml` but they target HA/staging-production environments (`replicaCount: 2`). A bare-metal variant is needed.
- cert-manager CRDs must be installed during the Helm install.
- The next task (m71.13) will configure the Let's Encrypt ClusterIssuer with Cloudflare DNS-01 for wildcard TLS.

## Decisions

- **Separate role**: Create `infra/ansible/roles/cert_manager/` following the pattern of m71.1–m71.11 (tasks, defaults, handlers, templates).
- **Re-use Helm CLI**: The Helm binary is already installed by the `traefik` role. The `cert_manager` role will use it directly rather than reinstalling.
- **Helm chart via CLI**: Use `helm upgrade --install` via Ansible `shell`/`command` modules, consistent with the `traefik` and `fluxcd` roles.
- **New values file for bare metal**: Create `infra/helm/cert-manager/values-baremetal.yaml` with:
  - `crds.enabled: true` and `crds.keep: true`
  - `replicaCount: 1` (single-node cluster — save RAM)
  - Sensible resource requests/limits for a 16 GB server
  - `prometheus.enabled: true` (metrics ready for Grafana Alloy later)
  - `webhook.replicaCount: 1`
  - `cainjector.enabled: true`, `replicaCount: 1`
  - `startupapicheck.enabled: true`
- **Pinned chart version**: Pin cert-manager Helm chart version in `defaults/main.yml` for reproducibility.
- **Add Helm repository**: Use `helm repo add jetstack https://charts.jetstack.io` and `helm repo update`.
- **Install into `platform` namespace**: `helm upgrade --install cert-manager jetstack/cert-manager -n platform`.
- **Idempotency**: `helm upgrade --install` is idempotent. Check if the release already exists with the expected chart version before running to minimize `changed` noise.
- **Verification**:
  - `helm list -n platform` shows cert-manager release deployed.
  - `kubectl get pods -n platform -l app.kubernetes.io/name=cert-manager` shows all pods Running/Ready.
  - `kubectl get pods -n platform -l app.kubernetes.io/name=webhook` shows webhook pod Running.
  - Test webhook responsiveness with a simple API check.
- **Enable in bootstrap.yml**: Uncomment the `cert_manager` role in `playbooks/bootstrap.yml`.
- **⚠️ Live server execution required**: This role will be executed against the live Netcup server (159.195.151.119). cert-manager installs mutating/validating webhooks that can briefly affect the API server. Validation must confirm webhook health before proceeding.

## References

- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.10` (Traefik Helm), `fluxvale-m71.8` (FluxCD operator)
- Blocks: `fluxvale-m71.13` (Let's Encrypt ClusterIssuer)
- Original epic task: `fluxvale-5au` (Task 2.5: cert-manager)
- cert-manager Helm chart docs: https://cert-manager.io/docs/installation/helm/
- Existing values file: `infra/helm/cert-manager/values.yaml`
- Existing roles pattern: `infra/ansible/roles/traefik/`, `infra/ansible/roles/fluxcd/`

## Validation

Executed on live Netcup server (159.195.151.119) on 2026-05-21:

- **Dry-run:** `ansible-playbook --check` — `ok=2, changed=1, failed=0` (values file copy only change)
- **First run:** `ansible-playbook` — `ok=10, changed=3, failed=0` (repo add, repo update, helm install changed)
- **Helm release:**
  ```
  helm list -n platform
  NAME         NAMESPACE  REVISION  UPDATED  STATUS    CHART                APP VERSION
  cert-manager platform   2         ...      deployed  cert-manager-v1.17.2  v1.17.2
  ```
- **cert-manager pods:**
  ```
  kubectl get pods -n platform -l app.kubernetes.io/instance=cert-manager
  NAME                                       READY   STATUS    RESTARTS   AGE
  cert-manager-8498566d85-mvlfb              1/1     Running   0          2m
  cert-manager-cainjector-749c5687c6-l968b   1/1     Running   0          2m
  cert-manager-webhook-7f4f5677bc-2bx4m      1/1     Running   0          2m
  ```
- **API service readiness:**
  ```
  kubectl get apiservice v1.cert-manager.io
  NAME                 SERVICE   AVAILABLE   AGE
  v1.cert-manager.io   Local     True        2m
  ```
- **CRDs installed:**
  ```
  kubectl get crd | grep cert-manager.io
  certificaterequests.cert-manager.io
  certificates.cert-manager.io
  challenges.acme.cert-manager.io
  clusterissuers.cert-manager.io
  issuers.cert-manager.io
  orders.acme.cert-manager.io
  ```
- **All acceptance criteria met:**
  - ✅ cert-manager Helm release installed in `platform` namespace
  - ✅ cert-manager pods Running/Ready (1/1 each)
  - ✅ webhook is responsive (API service `v1.cert-manager.io` Available=True)

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-20
- **Closed at:** _(pending — awaiting PR merge)_
- **Merged via:** PR #69
- **Outcome:** Created `infra/ansible/roles/cert_manager/` with idempotent installation of cert-manager v1.17.2 via Helm on the Netcup k3s cluster. Added `values-baremetal.yaml` tuned for single-node bare-metal. Validated live — all pods Running/Ready, API service Available=True.

**Post-automated-review fixes applied:**
- Removed `ignore_errors` on `helm repo add` in favor of precise `failed_when` filter
- Added explicit `securityContext` / `containerSecurityContext` (non-root, seccomp RuntimeDefault, drop ALL, read-only root FS, runAsUser: 1000) to all components
- Improved pod verification with jsonpath status phase checks
- Added retry logic to API service readiness check
- Tightened values file permissions to 0600
- Fixed `changed_when` on Helm install to only report on actual deploy/upgrade

**Post-engineer-review fixes applied:**
- Tightened pod verification `failed_when` to explicitly reject non-Running states (Pending, Failed, CrashLoopBackOff, Unknown)
- Removed empty `handlers/main.yml`

**Documentation added:**
- Created `docs/infra/rotate-ansible-vault-password.md` with full rotation procedure for the vault password and `~/.ansible_vault_pass` file
- Updated `docs/infra/server-provisioning.md` with step 3 (vault password setup) as part of engineer onboarding
- Updated `docs/infra/rotate-bitwarden-token.md` with cross-reference to the vault password rotation doc
