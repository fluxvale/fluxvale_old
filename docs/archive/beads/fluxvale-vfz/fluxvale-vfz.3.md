# fluxvale-vfz.3 — Auth integration: FluxVale identity → SFTP user model (SFTP surface)

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.7` · **Blocks:** `fluxvale-vfz.4`

## Goal

Build the FluxVale-identity → SFTP-user mapping **foundation for the SFTP surface**: a Req-based SFTPGo gateway client, the per-pod credential mapping (gateway user `p<id8>` with an sftpfs backend pointing at the pod's sidecar), and the sidecar internal-user (`sideuser`) bootstrap — validated end-to-end (Bypass unit tests + optional local-kind smoke). This is the capability layer that `fluxvale-vfz.4` wires into the pod lifecycle and exposes as the credential API.

> **Scope split (2026-07-17):** The WebClient OIDC SSO surface originally in this task is deferred to **`fluxvale-vfz.9`** (design spike — see Decisions). vfz.3 is now SFTP-only.

## Context

Fourth-layer task of the file-access epic. The shared gateway shipped in `.7` (PR #282, local-kind PoC green) and the per-pod sidecar shipped in `.2`. This task defines **how FluxVale talks to SFTPGo** and **how a pod's identity maps to a gateway SFTP user** — the connection layer that `.4` (credential lifecycle API) and `.5` (Pod Settings UI) build on.

**What vfz.3 inherits (exists on disk, tested):**
- `Pod.sftp_enabled` boolean (`pod.ex:513-517`) + DB column + sidecar-injection path (`deployment.ex:458-474`). Create-only today (not toggleable — `.5` widens this).
- Per-pod `sftpgo` ClusterIP Service on `:2022` (`pod.ex:864-872`) → the sftpfs target `sftpgo.app-<id8>.svc:2022`.
- Shared-gateway manifests at `infra/flux/base/sftpgo-gateway/` (Deployment, SFTP NodePort Service 30022, HTTP Service, IngressRoute `files.fluxvale.app`, PVC, middlewares). **SQLite-on-PVC data provider** (not PostgreSQL — see Decisions).
- Validated local-kind PoC + runbook (`infra/kubernetes/sftpgo-gateway-poc/README.md`, `docs/infra/sftpgo-operator.md`) documenting the exact REST shapes.

**What does NOT exist yet (vfz.3 builds or defers):**
- **No SFTPGo REST client** in `apps/platform/lib/flux_vale/clients/` (only `k8s/` lives there) → vfz.3 builds this.
- **No Ash resource / DB table** for SFTP creds → `fluxvale-vfz.4` owns this (vfz.3 is pure client code + tests).
- **No sidecar admin / internal-user bootstrap** → the sidecar ships with no env/creds today; vfz.3 builds the bootstrap *function*, `.4` wires it into deploy.

## Decisions

### Scope split — WebClient OIDC deferred to `fluxvale-vfz.9` (2026-07-17)
- **SFTP surface stays in vfz.3** (per-pod creds = one login = one pod, matching PikaPods — unambiguous).
- **WebClient OIDC SSO moved to spike `fluxvale-vfz.9`.** Verified in SFTPGo v2.7.4 source: OIDC maps **one ID-token username → exactly one SFTPGo user** (`internal/httpd/oidc.go:396` `GetUserWithGroupSettings(t.Username)`), and each gateway user has exactly one sftpfs backend = one pod. OIDC authenticates a *person* (one Authentik user) but resolves to *one pod's files* — a multi-pod owner cannot see all pods via a single OIDC login. The `.7` "single URL routes to the right pod" assumption does not hold as-stated. The spike determines whether one SFTPGo user can aggregate multiple sftpfs-backed virtual folders (elegant fix) or whether we fall back to per-pod WebClient / a FluxVale-side pod picker.
- **WebClient OIDC itself is Community-available** (de-risk): `internal/httpd/oidc.go` is AGPLv3 with **no build-tag and no `_disabled.go` pair** — by the runbook §1 gating rule (same rule that confirmed `sftpfs`), it compiles into `ghcr.io/drakkan/sftpgo`. The `docs.sftpgo.com/enterprise/` URL is a docs-site restructure artifact, not a license gate. No Enterprise license required; only the multi-pod routing design is open.

### `.3` / `.4` seam (confirmed 2026-07-17)
- **`.3` = the connection capability (client + mapping + bootstrap), test-validated, NOT wired into pod deploy.** Delivers a Req client module + sidecar `sideuser` bootstrap + gateway `p<id8>` user-creation functions, covered by Bypass unit tests. No Ash resource, no DB migration, no change to `pod.ex` deploy path or the sidecar manifest.
- **`.4` = the lifecycle surface.** Wires `.3`'s client into the pod deploy path (sidecar admin env via Secret on `sftp_enabled`, call bootstrap), adds the Ash cred resource + K8s Secret storage, and the public JSON:API `generate/rotate/revoke` at `/api/pods/:id/sftp`.

### Username scheme (PikaPods-parity, matches `.7`)
- Gateway SFTP user: **`p<id8>`** (e.g. `pab12cd34`), one per SFTP-enabled pod.
- Sidecar internal user: **`sideuser`** (the account the gateway's sftpfs connects as — per the PoC).
- sftpfs endpoint: `sftpgo.app-<id8>.svc.cluster.local:2022`, root `/data`.

### New SFTPGo Req client
- New module under `apps/platform/lib/flux_vale/clients/` (Req-based, per platform AGENTS.md "use `:req`"). Covers: admin token (basic-auth `GET /api/v2/token`), create/update/delete user with the sftpfs shape.
- Must honor runbook §2 gotchas: `filesystem.provider` is an **int** (SFTP = `5`); `sftpconfig.password` is a **KMS object** `{"status":"Plain","payload":"..."}`, NOT a bare string (the top-level user `password` IS a plain string). A unit test pins the bare-string 400 as a regression guard.
- **Testing: Mimic on `Req.request/1`** (the repo already ships `:mimic`; no new test dep). `Mimic.copy(Req)` added to `test/test_helper.exs`; tests stub the single `Req.request/1` entry point and assert on `opts[:json]` (the sftpfs payload) + `opts[:auth]`. This covers both the request shape (runbook gotchas) and the HTTP mechanics without a live server.

### SQLite baseline (reconcile stale doc)
- The shipped gateway is **SQLite-on-PVC** (`infra/flux/base/sftpgo-gateway/deployment.yaml`), not PostgreSQL. The original task doc's "PostgreSQL" wording (lines 12/19) was stale. **SQLite is the `.3` baseline** — the gateway user table is tiny (one row per SFTP-enabled pod) and the gateway is single-replica. PostgreSQL remains the documented upgrade path (set `SFTPGO_DATA_PROVIDER__DRIVER` + CloudNativePG creds) if HA/multi-replica is ever needed.

### No live-server execution
- vfz.3 is **local-only**: Bypass unit tests (no K8s, no DB) + an optional manual local-kind smoke against the existing PoC. No staging apply, no Ansible. Staging apply + SSH-port relocation remain `fluxvale-vfz.8` (live-server-execution, gated).

## Scope

**In scope:**
- New `FluxVale.Clients.SftpGo` Req client (token, create/update/delete user with sftpfs backend).
- Sidecar `sideuser` bootstrap function + gateway `p<id8>` user-creation function (the identity→SFTP-user mapping).
- Bypass-based unit tests proving the exact REST shapes (incl. the two §2 gotchas).
- Reconcile this doc's stale "PostgreSQL" wording → SQLite baseline (done above).

**Out of scope (deferred):**
- WebClient OIDC SSO → `fluxvale-vfz.9` (spike)
- Pod-deploy wiring, Ash cred resource, K8s Secret, public generate/rotate/revoke API → `fluxvale-vfz.4`
- Sidecar admin env injection into the manifest → `fluxvale-vfz.4`
- Gateway Flux-root wiring (`base/sftpgo-gateway` into `infra/flux/kustomization.yaml`) + staging apply → `fluxvale-vfz.8`
- Host-key pinning / sftpfs `fingerprints` hardening → `fluxvale-vfz.8`

## Validation

**Implemented (PASSED 2026-07-17):**

- **Mimic unit tests** (`test/flux_vale/clients/sftp_go_test.exs`, 21 tests) — `Mimic.copy(Req)` added to `test/test_helper.exs`; tests stub `Req.request/1`. Cover:
  - Pure mapping: `gateway_username/1`, `sftpfs_endpoint/1`, `build_gateway_user/3` (asserts `provider == 5` int + `sftpconfig.password` KMS object — the runbook §2 regression guards), `build_sidecar_user/1`, `kms_secret/1`.
  - HTTP: `token/1` (happy / missing-access_token / 401), `create_user/2` (happy / 400 propagation / transport error / lazy token fetch), `update_user/3`, `delete_user/2`.
  - `Error.from_response/1` all clauses.
- **Quality gate (local, on `origin/main` 19bbc5e):** `mix compile --warnings-as-errors`, `mix lint.ci`, `mix dialyzer` (0 errors), `MIX_ENV=test mix coveralls.json` → Platform **96.27%** (main 96.05%, **+0.23%**), patch clean (both new files at 100%).
- **Optional local-kind smoke (manual, not run):** exercise the client against the running PoC gateway+sidecar (`infra/kubernetes/sftpgo-gateway-poc/README.md`), SFTP a file through the provisioned `p<id8>` user, verify it lands at `/data`.
- No OpenAPI `types.ts` regen needed (`.3` adds no public Ash resource).

## References

- Parent epic: `fluxvale-vfz` · Depends on: `fluxvale-vfz.7` · Blocks: `fluxvale-vfz.4` · WebClient split: `fluxvale-vfz.9`
- `Pod.sftp_enabled`: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:513`
- Sidecar injection: `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:458-474`
- `sftpgo` Service: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:864-872`
- Gateway manifests: `infra/flux/base/sftpgo-gateway/` (Deployment env at `deployment.yaml:56-66`)
- PoC + runbook: `infra/kubernetes/sftpgo-gateway-poc/README.md`, `docs/infra/sftpgo-operator.md` (§2 REST shape, §3 admin bootstrap, §1 edition-gating rule)
- SFTPGo OIDC source (Community-gate verification): `internal/httpd/oidc.go` @ v2.7.4
- PikaPods SFTP model: https://docs.pikapods.com/manage/files

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-17
- **Closed at:** 2026-07-17
- **Merged via:** PR #296
- **Outcome:** Delivered `FluxVale.Clients.SftpGo` (Req REST client + pure identity→SFTP-user mapping) as the capability layer for `.4`. WebClient OIDC split to spike `fluxvale-vfz.9`. Local gates green (96.27%, +0.23%, patch clean); pending CI on PR #296.
