# fluxvale-vfz.13 — Bruno smoke collection for SFTP credential routes

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.10` (done) · **Independent of `fluxvale-vfz.12`**

## Goal
Bruno smoke collection covering the SFTP credential lifecycle routes from `fluxvale-vfz.10`:
`POST/GET/PATCH/DELETE /api/json/pods/:pod_id/sftp` (enable / get / rotate / disable).

## Context
Split from `fluxvale-vfz.12` on 2026-08-06 (the "manifest + verification" split). vfz.12 retained
the backend manifest work; this task took the verification half. **Independent of vfz.12** — it
depends only on vfz.10's already-merged routes. The Bruno requests hit the platform API, which
calls the shared *gateway* (already working); they never touch the per-pod sidecar admin.

## Scope
- 4 new `.bru` files under a new `bruno/sftp/` directory: `enable-sftp.bru` (POST),
  `get-sftp.bru` (GET), `rotate-sftp.bru` (PATCH), `disable-sftp.bru` (DELETE).
- Add a JS `tests` block to `bruno/pods/create-pod.bru` that does
  `bru.setVar('podId', res.body.data.id)` so the SFTP requests chain off the created pod.
- Bruno README note on ordering (dev-login → create-pod → sftp chain) + deferred-why for 403.

**Out of scope / deferred-why:** the 403 non-owner case — already covered by the platform test
suite (`sftp_credential_test.exs` non-owner block + inline ownership check in the `enable`
change fn). Multi-actor Bruno sessions are disproportionate for a smoke collection.

## Validation
- Bruno run (local platform + reachable gateway) covers enable → get → rotate → disable
  against a freshly created pod.

## References
- Parent epic: `fluxvale-vfz`
- Split from: `fluxvale-vfz.12`
- Depends on: `fluxvale-vfz.10` (routes)
- Routes: `POST/GET/PATCH/DELETE /api/json/pods/:pod_id/sftp`
- Bruno template: `bruno/pods/create-pod.bru`

## Completion
- **Status:** Pending (not yet claimed)
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
