# beads Task: fhb.1 — RBAC enabler: add pods/exec to platform ClusterRole

## Goal
Grant the `fluxvale-platform` service account the ability to read pods and exec into them, by adding `pods` (read) and `pods/exec` permissions to the `fluxvale-platform-deployer` ClusterRole — unblocking all file-ops work (`.2`–`.7`) in the Web File Manager epic.

## Context
This is the first task (and the critical-path gate) of the Web File Manager epic (`fluxvale-fhb`). The epic's chosen architecture runs every file operation via `kubectl exec` into the running app container (which has the PVC mounted at `/data`). That requires `pods/exec` on the platform SA — which the ClusterRole currently lacks.

The ClusterRole today (`infra/flux/rbac/platform-cluster-role.yaml`) has four rule blocks: namespaces, deployments, core resources (services/PVCs/secrets/configmaps), and Traefik IngressRoutes. It can deploy/stop/start pods (via Deployments) but cannot `exec` into them. `pods` read access is also absent — needed by the file-ops client (`.2`) to locate a pod and read its container/status info before exec'ing.

Unblocks `fluxvale-fhb.2` (K8s exec file-ops client). Also referenced (now decoupled) by the SFTP epic `fluxvale-vfz`, but that epic chose a sidecar architecture and no longer depends on this.

## Decisions

- **Verbs scope — read-only `pods` + `create` on `pods/exec`.** The platform SA manages app lifecycles via Deployments; raw pods are created/owned by the Deployment controller, so the SA needs no `create`/`delete`/`update` on `pods`. Grant only `get`, `list`, `watch` on `pods`, and `create` on `pods/exec` (exec is a create-subresource action). This is the minimal set — least-privilege.
- **Two rule blocks for precise least-privilege.** Combining `pods` and `pods/exec` in one block (the common idiom) would also grant `create` on `pods`, which is broader than needed and would draw a flag in RBAC review. Splitting keeps each resource's verb set minimal and self-documenting.
- **Flux-managed apply — no direct `kubectl apply`.** This manifest lives under `infra/flux/rbac/` and is reconciled by FluxCD. The change ships via GitOps (commit → merge → Flux reconciles onto staging), not a manual apply.
- **Pure infra change — no `apps/` code touched.** No coverage/dialyzer/test gates apply; quality gate is YAML validity (kubectl client-side dry-run) plus a FluxCD GitOps review.
- **Cluster-wide scope (ClusterRole), accepted.** The platform creates `app-<id>` namespaces dynamically and doesn't hold `roles`/`rolebindings` to self-manage per-namespace Roles, so a namespaced Role isn't practical today. The SA already has cluster-wide `secrets` CRUD (effectively god-privileged), so adding cluster-wide `pods/exec` does not materially expand the blast radius. Flagged for a future hardening epic (scope down `secrets` + `pods/exec` together).
- **`watch` on `pods` kept.** The existing pod-detail UI (`apps/web/src/pages/pods/[id].tsx`) and the upcoming file browser benefit from live pod status; `watch` is harmless and forward-looking.
- **Production gets the grant on merge, accepted.** The permission is inert until the backend exec client (`fhb.2`–`.3`) ships, and adds no practical attack surface beyond the SA's existing `secrets` access. Splitting into a staging-only role would be a larger architectural change for marginal benefit; deferred.
- **⚠️ Live server execution required for *validation* (post-merge, separate step).** Confirming the permission actually works means `kubectl exec`-ing as the platform SA against staging — a live-server action. That verification is gated on explicit engineer permission (see AGENTS.md Live Server Execution Rule) and the `live-server-testing` skill, and runs *after* this PR merges. The PR itself only ships the manifest.

## References
- Parent epic: `fluxvale-fhb` (doc: `docs/beads/fluxvale-fhb.md`)
- Blocks: `fluxvale-fhb.2` (K8s exec file-ops client)
- File changed: `infra/flux/rbac/platform-cluster-role.yaml`
- Bindings (unchanged, grant this role to the SA): `infra/flux/rbac/platform-staging-binding.yaml`, `infra/flux/rbac/platform-production-binding.yaml`
- Kustomization: `infra/flux/rbac/kustomization.yaml`
- Existing role-scope doc (confirms what the ClusterRole granted pre-fhb): `docs/beads/fluxvale-j24/fluxvale-j24.1.md`

## Validation

- [x] YAML parses and verb sets confirmed least-privilege (6 rule blocks; `pods`=(get,list,watch), `pods/exec`=(create))
- [ ] Flux reconciles the ClusterRole onto staging after merge
- [ ] On staging, `kubectl auth can-i create pods/exec --as=system:serviceaccount:fluxvale-staging:fluxvale-platform` returns `yes` (live — gated on explicit permission, post-merge)
- [ ] A test exec call from the platform (e.g. via Kubereq) returns pod stdout

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-08
- **Closed at:** 2026-07-08
- **PR:** https://github.com/fluxvale/fluxvale/pull/257
- **Merged via:** PR #257 (squash)
- **Outcome:** Added `pods` (read-only: get/list/watch) and `pods/exec` (create) to the `fluxvale-platform-deployer` ClusterRole, unblocking the Web File Manager epic's exec-based file-ops work (`fhb.2`+).
- **Pending:** Post-merge staging exec verification (`kubectl auth can-i create pods/exec --as=system:serviceaccount:fluxvale-staging:fluxvale-platform` → `yes`) — a live-server action gated on explicit engineer permission.
