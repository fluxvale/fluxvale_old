# beads Task: m71.8 — FluxCD Operator

## Goal
Create an Ansible role (`infra/ansible/roles/fluxcd/`) that installs the FluxCD controllers (source-controller, kustomize-controller, helm-controller, notification-controller) on the k3s cluster and the `flux` CLI on the server.

## Context
This is Task 2.3a of the Server Provisioning epic (m71). It follows k3s installation (m71.5) and precedes GitOps bootstrap (m71.9). The controllers must be running before we can install Traefik (m71.10), cert-manager (m71.12), CloudNativePG (m71.14), or Grafana Alloy (m71-jfr).

Key considerations:
- k3s is already installed with `--disable traefik` (m71.5 closed).
- kubeconfig is available at `/etc/rancher/k3s/k3s.yaml` and symlinked to `/root/.kube/config` on the server.
- This task installs the operators only; GitOps bootstrap (connecting to this git repo) is m71.9.
- The `fluxcd` role directory already exists in `infra/ansible/roles/` but is empty.

## Decisions

- **Separate role**: Create `infra/ansible/roles/fluxcd/` following the pattern of m71.1–m71.5.
- **Install flux CLI on the server**: Download the official `flux` binary to `/usr/local/bin/` via the Flux install script or direct release download. This lets us run `flux install` and `flux check` directly on the server where kubeconfig is already present.
- **`flux install` (not bootstrap)**: Use `flux install` to deploy controllers into the `flux-system` namespace without configuring GitOps. GitOps bootstrap is deferred to m71.9.
- **Pinned version**: Pin to a specific FluxCD release (e.g., v2.5.1 — latest stable) for reproducibility.
- **Components**: Install `source-controller,kustomize-controller,helm-controller,notification-controller` only. Image reflector/automation controllers are deferred until needed.
- **Idempotency**: Check if `flux` binary already exists with the correct version before downloading. `flux install` itself is idempotent.
- **Verification**: After install, run `flux check` and `kubectl get pods -n flux-system` to confirm all pods are Ready.
- **Enable in bootstrap.yml**: Uncomment/add the `fluxcd` role in `playbooks/bootstrap.yml`.

## References
- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.5` (k3s single-node server)
- Blocks: `fluxvale-m71.10` (Traefik), `fluxvale-m71.12` (cert-manager), `fluxvale-m71.14` (CloudNativePG), `fluxvale-m71.9` (FluxCD GitOps), `fluxvale-jfr` (Grafana Alloy)
- Flux install docs: https://fluxcd.io/flux/installation/
- Flux GitOps bootstrap docs: https://fluxcd.io/flux/installation/bootstrap/gitHub/
- Existing flux README: `infra/flux/README.md`

## Validation

Executed on live Netcup server (159.195.151.119):

- **First run:** `changed=3` (flux install script download, flux CLI install, flux controllers install), `failed=0`
- **Second run (idempotency):** `changed=1` (only `flux install` command module reports changed; actual cluster state is unchanged), `failed=0`
- **Flux CLI version:**
  ```
  flux: v2.8.7
  ```
- **Flux check:**
  ```
  ✔ Kubernetes 1.36.0+k3s1 >=1.33.0-0
  ✔ distribution: flux-v2.8.7
  ✔ bootstrapped: false
  ✔ helm-controller: deployment ready
  ✔ kustomize-controller: deployment ready
  ✔ notification-controller: deployment ready
  ✔ source-controller: deployment ready
  ✔ all checks passed
  ```
- **FluxCD pods (flux-system namespace):**
  ```
  NAME                                       READY   STATUS    RESTARTS   AGE
  helm-controller-5776784df8-z6qhg           1/1     Running   0          ~2m
  kustomize-controller-98777d78c-pqfrf       1/1     Running   0          ~2m
  notification-controller-84cb79c4fb-4k2w6   1/1     Running   0          ~2m
  source-controller-d9b456b4b-wm52j          1/1     Running   0          ~2m
  ```
- **All acceptance criteria met:** flux CLI installed, all controllers running, `flux check` healthy

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-18
- **Closed at:** 2026-05-18
- **Merged via:** PR #41
- **Outcome:** Created `infra/ansible/roles/fluxcd/` with idempotent installation of FluxCD v2.8.7 CLI and controllers (source, kustomize, helm, notification) on the Netcup k3s cluster. Validated live — all pods Running/Ready, `flux check` passes.
