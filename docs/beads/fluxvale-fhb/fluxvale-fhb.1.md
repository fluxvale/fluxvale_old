# fluxvale-fhb.1 — RBAC enabler: add pods/exec to platform ClusterRole

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** —

## Goal
Add `pods/exec` and `pods` (read) permissions to the `fluxvale-platform-deployer` ClusterRole so the platform SA can exec into app pods for file operations.

## Context
First sub-task of the Web File Manager epic (`fluxvale-fhb`). The platform SA's ClusterRole currently grants `deployments`, `services`, `persistentvolumeclaims`, `secrets`, `configmaps`, `ingresses`, `ingressroutes` — but **not** `pods` or `pods/exec` (confirmed in `docs/beads/fluxvale-j24/fluxvale-j24.1.md:22`). Every subsequent task in this epic (and potentially the SFTP epic's exec-backed option) depends on this permission being available.

Also a dependency candidate for `fluxvale-vfz.1` (SFTP spike) if the spike selects an exec-backed architecture.

## Decisions
- **Minimal permission scope:** `pods/exec` (for exec calls) + `pods` (get/list, to discover the running pod name before exec-ing). No `pods/*` blanket.
- **Update both staging and production bindings** if the role is shared. Verify the role is applied via FluxCD (it's in `infra/flux/rbac/`).

## Scope
- Edit `infra/flux/rbac/platform-cluster-role.yaml` — add `pods` and `pods/exec` verbs
- Apply on staging cluster (FluxCD will reconcile, or manual `kubectl apply`)
- Verify the platform SA can exec into a test pod

## Validation
- `kubectl auth can-i exec pods --as=system:serviceaccount:fluxvale:fluxvale-platform` returns `yes` on staging
- A test exec call from the platform (e.g. via Kubereq) returns pod stdout

## References
- Parent epic: `fluxvale-fhb`
- ClusterRole file: `infra/flux/rbac/platform-cluster-role.yaml`
- Existing role scope doc: `docs/beads/fluxvale-j24/fluxvale-j24.1.md:22`
- Blocks: `fluxvale-fhb.2` (K8s exec client)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
