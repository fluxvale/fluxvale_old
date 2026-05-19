# beads Task: m71.9 — FluxCD GitOps Bootstrap

## Goal

Configure FluxCD to watch the `fluxvale` GitHub repository and continuously sync Kubernetes manifests from `infra/flux/` to the k3s cluster via GitOps.

## Context

This is Task 2.3b of the Server Provisioning epic (m71). It follows the installation of FluxCD controllers (m71.8) and must be completed before platform services (Traefik m71.10, cert-manager m71.12, CloudNativePG m71.14) can be deployed via FluxCD.

Current state on the Netcup server (159.195.151.119):
- A single k3s cluster is running (m71.5 — single-node with `--cluster-init`)
- FluxCD controllers are installed and healthy in `flux-system` namespace (m71.8)
- `flux check` reports `bootstrapped: false` — no GitRepository or Kustomization exists yet
- The `flux` CLI is available at `/usr/local/bin/flux`
- kubeconfig is at `/root/.kube/config`

**Multi-cluster note:** Task 2.2 (v5n — three independent k3s clusters) is still open. The current automation targets the single existing cluster. When v5n is implemented, this bootstrap step will need to be run per-cluster (prod, staging) with the appropriate kubeconfig. The design should be forward-compatible.

**Existing documentation:** `infra/flux/README.md` already documents the intended `flux bootstrap git` command with `--path=infra/flux`.

## Decisions

- **Extend the `fluxcd` role**: Add bootstrap tasks to `infra/ansible/roles/fluxcd/` rather than creating a separate role. The bootstrap is logically a continuation of the same FluxCD setup.
- **`flux bootstrap git` (not `flux bootstrap github`)**: Use the generic `flux bootstrap git` command with SSH authentication. The `flux bootstrap github` variant requires a GitHub PAT with `admin:public_key` scope, which we do not want to hardcode in Ansible inventory/defaults. `flux bootstrap git` generates an SSH key pair on the server and creates the GitRepository + Kustomization resources automatically.
- **Manual resource creation instead of `flux bootstrap git`**: `flux bootstrap git` requires the deploy key to already exist on GitHub before running (it clones the repo to verify access). Since we want to generate the key and show it to the operator first, we use manual K8s resource creation instead:
  1. Generate SSH key pair with `ssh-keygen`
  2. Create `flux-system` secret in cluster with `identity` (private key) and `known_hosts`
  3. Create `GitRepository` resource pointing to repo with `secretRef`
  4. Create `Kustomization` resource pointing to `infra/flux`
  5. Print public key for operator to manually add to GitHub
  This achieves the same GitOps result while maintaining our security choice of not storing GitHub PATs in our infrastructure code.
- **Read-only deploy keys (recommended)**: Each cluster's deploy key should be configured as **read-only** on GitHub. This is sufficient for the `source-controller` to fetch manifests. Write access is only needed for image automation controllers (excluded in this task) or `flux bootstrap` self-management (which we do manually instead). Read-only is safer: if a server is compromised, the attacker cannot push malicious manifests to the repository. If image automation is added later, the deploy key can be upgraded to write access.
- **Dynamic known_hosts**: The role fetches GitHub's actual SSH host key at runtime using `ssh-keyscan` instead of hardcoding it, ensuring we always have the correct key even if GitHub rotates it.
- **Sync path: `infra/flux`**: The Kustomization will point to `infra/flux/` in the repo. This aligns with the existing README documentation and keeps FluxCD-specific manifests separate from Ansible/Helm/OpenTofu files in `infra/`. The `flux bootstrap git` command will also create `infra/flux/flux-system/gotk-sync.yaml` and `gotk-components.yaml` in the repo, which we will commit.
- **Idempotency**: The Ansible role checks if the `flux-system` Kustomization already exists before running `flux bootstrap git`. This ensures the bootstrap task is truly idempotent and safe to re-run.
- **Forward-compatible with multi-cluster**: The role uses a configurable `fluxcd_kubeconfig` variable (already present in defaults). When v5n introduces multiple clusters, the playbook can invoke the role multiple times with different kubeconfig paths.
- **Components match existing install**: The bootstrap will use the same component list as the `flux install` step (`source-controller,kustomize-controller,helm-controller,notification-controller`) to avoid drift.
- **Branch: `main`**: The GitRepository will track the `main` branch.
- **No image automation controllers yet**: `image-reflector-controller` and `image-automation-controller` are excluded from `m71.8` and this task. Automated image tag updates for production will be handled by a GitHub Actions workflow in `m71.16` (CI Docker Images), not by FluxCD natively.
- **Rollback strategy (future):** For production, rollbacks will be done by reverting the production image bump commit on `main` and creating a new GitHub release (e.g., v1.2.4 after reverting v1.2.3). This ensures tags always reflect actual released state and never drift from `main`.
- **Task scope updated:** `m71.16` (CI Docker Images) acceptance criteria updated to include: staging deploy on every `main` push, production deploy only on GitHub release (marked as latest), no production deploy on raw git tag push.
- **⚠️ Live server execution required**: Running the Ansible bootstrap playbook against the Netcup server (159.195.151.119) will modify live infrastructure. We must ask for explicit user permission before executing (per AGENTS.md Live Server Execution Rule).

## References

- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.8` (FluxCD Operator)
- Blocks: `fluxvale-m71.10` (Traefik), `fluxvale-m71.12` (cert-manager), `fluxvale-m71.14` (CloudNativePG), `fluxvale-jfr` (Grafana Alloy)
- Related open task: `fluxvale-v5n` (Task 2.2: three k3s clusters)
- CI/CD integration: `fluxvale-m71.16` (CI Docker Images — updated with release-based production deploy acceptance criteria)
- Existing FluxCD README: `infra/flux/README.md`
- Existing FluxCD role: `infra/ansible/roles/fluxcd/`
- Flux bootstrap docs: https://fluxcd.io/flux/installation/bootstrap/gitHub/
- Flux GitRepository/Kustomization docs: https://fluxcd.io/flux/components/

## Validation Results

1. **Ansible run**: ✅ Executed successfully against Netcup server (159.195.151.119). `changed=5`, `failed=0`.
2. **Flux check**: ✅ All controllers healthy. Note: `bootstrapped: false` because we use manual resource creation instead of `flux bootstrap git`, but functionally equivalent.
3. **GitRepository status**: ✅ `flux-system` source is `Ready` with revision `main@sha1:a1661e9e` (latest merge commit).
4. **Kustomization status**: ✅ `flux-system` kustomization is `Ready` with `Applied revision: main@sha1:a1661e9e`.
5. **Deploy key**: ✅ Read-only deploy key added manually to GitHub. SSH authentication successful.
6. **Auto-sync test**: ✅ `ConfigMap/fluxcd-sync-test` created in `flux-system` namespace at 2026-05-19T09:26:44Z by FluxCD kustomize-controller. Labels confirm: `kustomize.toolkit.fluxcd.io/name: flux-system`.
7. **Idempotency**: ✅ Re-run of Ansible role skips all K8s resource creation (`Create FluxCD Git secret`, `Create FluxCD GitRepository`, `Create FluxCD Kustomization` all skipped). Only `flux install` and `ssh-keygen` report changed (expected, non-destructive).
8. **Customer app interference**: ✅ No pods in `fluxvale-staging` or `fluxvale-production` namespaces were affected. Only `flux-system` namespace was modified.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-19
- **Closed at:** 2026-05-19
- **Merged via:** PR #46
- **Outcome:** FluxCD GitOps bootstrap implemented with manual K8s resource creation. SSH deploy key generated per-cluster, read-only access configured on GitHub. GitRepository and Kustomization resources created and healthy on Netcup k3s cluster.
