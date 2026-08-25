# fluxvale-vfz.12 — Sidecar admin-env manifest + deploy-path admin Secret

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.10` · **Blocks:** `fluxvale-vfz.6`, `fluxvale-vfz.14`

## Goal
Inject the SFTPGo sidecar admin environment into the pod Deployment manifest so the sidecar boots with a reachable REST admin API (enabling later `sideuser` provisioning), and materialize the backing admin Secret in the pod's namespace.

## Context
The backend half of the credential split (replaces `fluxvale-vfz.4`). **Split 2026-08-06:** the
Bruno smoke-collection half moved to `fluxvale-vfz.13`; the sidecar `sideuser`-provisioning gap
moved to `fluxvale-vfz.14`. vfz.12 is now the manifest + Secret work only.

The sidecar manifest injection was deferred from `fluxvale-vfz.3` (doc line 64). Today
`build_sftpgo_sidecar/1` (`deployment.ex:460-474`) sets ZERO env — only image / ports / resources
/ volumeMount — so the sidecar's port-8080 admin API is unusable.

## Research findings (verified 2026-08-06)

- **Sidecar builder sets ZERO env today.** `build_sftpgo_sidecar/1`
  (`apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:460-474`).
- **Gateway admin password is already a Secret.** `infra/ansible/roles/fnox/defaults/main.yml:33`
  declares `sftpgo-gateway-admin` (namespace `platform`, key
  `SFTPGO_DEFAULT_ADMIN_PASSWORD`), mapped in `infra/secrets/fnox.toml:65`. The platform reads
  it via `runtime.exs:164` (`SFTPGO_ADMIN_PASSWORD`) to authenticate to the gateway admin API.
- **`secretKeyRef` is namespace-scoped.** The gateway Secret is in `platform`; sidecars run in
  `app-<id8>` namespaces. A sidecar manifest cannot cross-reference the `platform` Secret — the
  deploy path must materialize a sidecar-admin Secret in each app namespace.
- **`sideuser` is NOT provisioned anywhere yet** (moved to `fluxvale-vfz.14`).

## Decisions

- **Sidecar admin bootstrap (runbook §3).** Inject the three SFTPGo env vars into the sidecar
  container, matching the validated gateway pattern:
  - `SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN` = `"true"` (plain)
  - `SFTPGO_DEFAULT_ADMIN_USERNAME` = `"admin"` (plain)
  - `SFTPGO_DEFAULT_ADMIN_PASSWORD` → `secretKeyRef` (never plaintext — runbook §3 prod rule)
- **Sidecar-admin Secret created in the deploy path (scope expansion — flagged).** The manifest
  references a Secret named `sftpgo-sidecar-admin` (key `SFTPGO_DEFAULT_ADMIN_PASSWORD`) in the
  pod's own `app-<id8>` namespace. vfz.12 adds a small `maybe_create_sftp_admin_secret` step to
  the deploy path (mirroring `maybe_create_sftp_service` at `pod.ex:1025`), writing the
  platform's configured admin password (`SFTPGO_ADMIN_PASSWORD` app env) into the app namespace.
  Deliberate, minimal expansion beyond "manifest only" — without it the `secretKeyRef` dangles
  and the sidecar fails to start. Shared password is acceptable: the sidecar admin API is
  cluster-internal (only the platform/gateway reaches it); it is not the per-user SFTP credential.
- **No explicit teardown for the sidecar-admin Secret.** The deploy path's `teardown_k8s_resources`
  deletes the `app-<id8>` namespace last, which garbage-collects every resource in it (including
  `sftpgo-sidecar-admin`). An explicit `safe_delete` is redundant; adding it would also churn the
  teardown tests, which is `vfz.11`'s surface. Left to namespace GC now; `vfz.11` may add explicit
  deletion if it wants symmetry.
- **Admin password resolves to a plain string in all envs.** `config.exs:84` sets
  `admin_password: "admin"` (a string); `runtime.exs:164` overrides it in prod to
  `System.get_env("SFTPGO_ADMIN_PASSWORD", "admin")`. The `{:system, "..."}` tuple in the
  `sftp_go.ex` moduledoc is a misleading example, never actually used — so `sidecar_admin_password/0`
  is a one-line `Keyword.get/3` with no branch-coverage concerns.

## Scope
**In scope:**
- `deployment.ex` `build_sftpgo_sidecar/1` — inject the 3 admin-bootstrap env vars (2 plain +
  1 `secretKeyRef` to `sftpgo-sidecar-admin`).
- `pod.ex` deploy path — add `maybe_create_sftp_admin_secret` alongside
  `maybe_create_sftp_service` (creates `sftpgo-sidecar-admin` Secret in the app namespace).
- Deployment unit test — assert the env block + `secretKeyRef` shape; assert unchanged for
  `sftp_enabled: false`.
- Pod deploy-path test — assert the `sftpgo-sidecar-admin` Secret is created on `sftp_enabled` deploy.

**Out of scope:**
- Bruno smoke collection → `fluxvale-vfz.13`
- Sidecar `sideuser` provisioning → `fluxvale-vfz.14`
- Ash actions/routes → `fluxvale-vfz.10` (done)
- Pod deploy/teardown gateway-user lifecycle wiring → `fluxvale-vfz.11`

## Validation
- A `sftp_enabled` pod's rendered sidecar manifest includes the 3 env vars with the password as
  a `secretKeyRef` (not plaintext); manifest is unchanged for `sftp_enabled: false`.
- Deploy-path test: `sftp_enabled` deploy creates the `sftpgo-sidecar-admin` Secret in the app
  namespace.
- `mix precommit` clean (lint + credo + format + tests).
- No `types.ts` regen needed (no Ash attribute changes). No migration (no schema changes).

## References
- Parent epic: `fluxvale-vfz`
- Split into: `fluxvale-vfz.13` (Bruno), `fluxvale-vfz.14` (sideuser)
- Depends on: `fluxvale-vfz.10`
- Blocks: `fluxvale-vfz.6`, `fluxvale-vfz.14`
- Sidecar builder: `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:460`
- Deploy path: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:1025` (`maybe_create_sftp_service`)
- SFTPGo client: `apps/platform/lib/flux_vale/clients/sftp_go.ex`
- Gateway admin Secret: `infra/ansible/roles/fnox/defaults/main.yml:33` + `infra/secrets/fnox.toml:65`
- SFTPGo runbook (admin bootstrap §3): `docs/infra/sftpgo-operator.md`

## Completion
- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Closed at:** 2026-08-06
- **Merged via:** PR #325
- **Outcome:** Sidecar boots with a reachable admin API (3 env vars + `secretKeyRef`); deploy path creates the `sftpgo-sidecar-admin` Secret in the app namespace. Split off vfz.13 (Bruno) and vfz.14 (sideuser) during this PR.
