# fluxvale-vfz.12 — Sidecar admin-env manifest + Bruno smoke collection

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.10` · **Supersedes:** `fluxvale-vfz.4`

## Goal
Inject the SFTPGo sidecar admin environment into the pod Deployment manifest (so the sidecar's admin API is reachable for `sideuser` provisioning) and add the Bruno smoke collection covering the credential lifecycle (enable/rotate/disable/get + the 403 non-owner case). This is the **manifest + verification** split out of the superseded `fluxvale-vfz.4`.

## Context
Third sub-task of the credential split (replaces `fluxvale-vfz.4`). The sidecar manifest injection was explicitly deferred from `fluxvale-vfz.3` (its doc line 64). The Bruno collection exercises the routes landed in `fluxvale-vfz.10` — there are no SFTP requests in the collection today (`bruno/` has only auth/clusters/domains/health/pods). Together with `.10` (API) and `.11` (lifecycle), this completes the end-to-end credential flow that `fluxvale-vfz.6` (closeout) verifies on staging.

## Decisions
- **Sidecar manifest:** extend `build_sftpgo_sidecar/1` (`apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:458`) to inject the admin env (e.g. `SFTPGO_ADMIN_USER` / `SFTPGO_ADMIN_PASSWORD` from a Secret) so the sidecar boots with a reachable admin API. Exact env keys/mechanism decided in this task's planning (consult the SFTPGo runbook `docs/infra/sftpgo-operator.md` §3 admin bootstrap).
- **Bruno requests:** add under `bruno/pods/` (or a new `bruno/sftp/`), following the existing `create-pod.bru` template (`{{baseUrl}}/api/json/pods`, JSON:API `vnd.api+json` content type, `assert` blocks). 4-5 files: enable, rotate, disable, get, + 403 non-owner.
- **403 case:** the current collection has only the single `dev-login` actor. The 403 test may need a second actor/session — flag if the harness needs extending.

## Scope
**In scope:**
- `deployment.ex` sidecar admin-env injection (`build_sftpgo_sidecar`)
- 4-5 new `.bru` files (enable/rotate/disable/get + 403)
- Bruno README update if the 403 case needs a new actor/harness note

**Out of scope:**
- Ash actions/routes → `fluxvale-vfz.10`
- Pod deploy/teardown lifecycle wiring → `fluxvale-vfz.11`

## Validation
- A `sftp_enabled` pod's sidecar manifest includes the admin env; sidecar boots with a reachable admin API
- Bruno run (local) covers enable/rotate/disable/get and the 403 case passes
- Manifest generation unchanged for `sftp_enabled: false` pods

## References
- Parent epic: `fluxvale-vfz`
- Supersedes: `fluxvale-vfz.4`
- Depends on: `fluxvale-vfz.10` (routes for Bruno to exercise)
- Blocks: `fluxvale-vfz.6` (closeout)
- Sidecar builder: `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:458`
- SFTPGo runbook (admin bootstrap §3): `docs/infra/sftpgo-operator.md`
- Bruno collection: `bruno/` (template: `bruno/pods/create-pod.bru`)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
