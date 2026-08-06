# fluxvale-vfz.11 — Wire SFTP creds into pod deploy/teardown lifecycle

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.10` · **Supersedes:** `fluxvale-vfz.4`

## Goal
Wire SFTP credential provisioning into the pod **deploy** path (auto-provision the gateway user + `SftpCredential` row + credential Secret when a `sftp_enabled` pod deploys) and the **teardown** path (delete all three when the pod is destroyed). This is the **lifecycle integration** split out of the superseded `fluxvale-vfz.4` — the riskier diff against the heavily-tested deploy/teardown pipelines, isolated for focused review.

## Context
Second sub-task of the credential split (replaces `fluxvale-vfz.4`). Consumes the `SftpCredentialOperations` module + `SftpGo`/`Secret` call patterns landed in `fluxvale-vfz.10` (PR #317). The deploy pipeline already creates the `sftpgo` Service (`pod.ex:918` `maybe_create_sftp_service`) and the `sftpgo-sidecar-admin` Secret (`pod.ex:915` `maybe_create_sftp_admin_secret`, vfz.12); this task adds the gateway-user + cred-Secret + DB-row provisioning alongside them. The teardown path (`pod.ex:958` `teardown_k8s_resources`) already deletes the `sftpgo` Service (`pod.ex:968`); this task adds the gateway-user + cred-Secret + DB-row deletion early in teardown.

Verified against the current `origin/main` (post vfz.10 + vfz.12) on 2026-08-06.

## Decisions

- **Call `SftpCredentialOperations`, not raw `SftpGo`.** The original `.4` plan called `SftpGo.create_user/2` + `Secret.create/4` directly. vfz.10 since shipped `SftpCredentialOperations.provision/1` / `deprovision/1` which already encapsulate exactly this (gateway user + `app-sftp-creds` Secret). Add two new lifecycle operations to `operations.ex` — `provision_on_deploy/1` and `deprovision_on_teardown/1` — that wrap the existing primitives plus the DB-row lifecycle. The deploy/teardown pipeline calls these; it never touches `SftpGo` directly.

- **Deploy path creates the `SftpCredential` DB row (key decision).** `sftp_enabled` is settable at pod creation (`pod.ex:183`), so a pod can deploy with SFTP on **before** any row exists. `provision/1` only creates the K8s/SFTPGo resources (gateway user + Secret) — it does NOT create the Ash row (that's the resource's job in the `:enable` action). The deploy path must therefore create the row itself, storing the `sftpgo_user_id` returned by `provision/1`, so that (a) the later `:rotate`/`:disable` API actions find a row to operate on, and (b) teardown can read the `sftpgo_user_id` to delete the gateway user. This unifies the deploy-auto-provision and API-`:enable` flows onto the same end state: a `SftpCredential` row + gateway user + Secret.

- **Idempotency on deploy.** A pod that was API-`:enable`d (row already exists) and then redeployed must NOT double-provision. `provision_on_deploy/1` checks `SftpCredential.by_pod/1` first; if a row already exists, it returns `:ok` without provisioning. This guards the only double-provision vector (enable → redeploy).

- **Deploy: provisioning failure propagates as deploy failure.** Provisioning is a step in `deploy_k8s_resources/4`'s `with` chain (`pod.ex:907`), placed after `maybe_create_sftp_service` (`pod.ex:918`). A `{:error, _}` short-circuits the chain → `perform_k8s_deploy` marks the pod `:error` (creds must exist before the pod reaches `:ready`). This matches the existing "every K8s step must succeed" contract.

- **Teardown: resilient / best-effort.** Deprovision runs at the **start** of `teardown_k8s_resources/2` (`pod.ex:958`), before any K8s resource is deleted. It deletes the gateway user (global SFTPGo resource — namespace GC won't touch it), the `app-sftp-creds` Secret, and the `SftpCredential` DB row. Unlike deploy, teardown is **best-effort**: a transient SFTPGo outage must NOT block pod destruction. Network errors are logged + swallowed (`Logger.warning`, return `:ok`), mirroring the existing `safe_delete` tolerance for `:not_found`.

- **DB-row deletion is required (FK is RESTRICT).** `sftp_credentials_pod_id_fkey` (`migration 20260723005325`) has no `on_delete` clause → defaults to RESTRICT, identical to the domains FK. `Ash.destroy(pod)` at `pod.ex:746` would fail if the row still references the pod. The row is deleted directly via `FluxVale.Repo.delete/1` (mirroring `delete_domain_record` at `pod.ex:992`), swallowing errors so a row that's somehow already gone doesn't abort teardown.

- **New operations:**
  - `SftpCredentialOperations.provision_on_deploy(pod)` — idempotent: skip if row exists; else `provision(pod)` + `Ash.create` the row with `sftpgo_user_id`. Returns `:ok | {:error, _}`.
  - `SftpCredentialOperations.deprovision_on_teardown(pod)` — best-effort: look up row; if found, `deprovision(credential)` (gateway user + Secret) swallowing network errors, then `Repo.delete` the row. If not found, `:ok`.

- **No AshOban trigger.** This wires into the EXISTING `:perform_deploy` change pipeline (`pod.ex:706`, via `deploy_k8s_resources`) and the `:perform_teardown` after_action (`perform_teardown.ex`, via `teardown_k8s_resources`) — no new trigger, no new action.

- **Never-deployed pods are unaffected.** The synchronous hard-delete path for never-deployed pods (`pod.ex:251-257`, no namespace) never created a row (rows are only created by `:enable` or deploy-path provisioning), so no cred cleanup is needed there.

## Scope
**In scope:**
- `SftpCredentialOperations` — add `provision_on_deploy/1` + `deprovision_on_teardown/1` (reuses existing `provision/1`, `deprovision/1`, `SftpCredential.by_pod/1`).
- `pod.ex` deploy path — add one `with` step to `deploy_k8s_resources/4` (`pod.ex:907`) calling `provision_on_deploy`, gated on `sftp_enabled: true && storage_gb > 0` (matches the existing `maybe_create_sftp_service` guard).
- `pod.ex` teardown path — add `deprovision_on_teardown` call at the start of `teardown_k8s_resources/2` (`pod.ex:958`), before the `safe_delete` chain.
- Integration tests: provision-on-deploy (gateway user + Secret + row created); idempotent re-deploy (no double-provision); delete-on-destroy (all three gone + tolerates already-missing); teardown with gateway unreachable (resilient, row still deleted).
- Regression: existing deploy/teardown tests must stay green (96.27%+ baseline).
- The `ash.codegen` nullable-drift cleanup on `pods`, if codegen fires (no schema change is expected here — no new attributes — so codegen should not run).

**Out of scope:**
- The Ash actions/routes themselves → `fluxvale-vfz.10` (done)
- Sidecar manifest injection → `fluxvale-vfz.12` (done)
- Sidecar `sideuser` provisioning → `fluxvale-vfz.14`
- Bruno smoke collection → `fluxvale-vfz.13`

## Validation
- A `sftp_enabled` pod deploy provisions the gateway user + `app-sftp-creds` Secret + `SftpCredential` row — ✓ (test "deploy with sftp_enabled provisions SFTP gateway user + cred Secret + row")
- A re-deploy of an already-enabled pod does NOT double-provision (idempotent) — ✓ (test "re-deploy of an already-enabled pod does not double-provision"; `reject(SftpGo, :create_user)`)
- Deploy fails → `:error` when gateway user creation fails, no orphan row — ✓ (test "deploy fails when SFTP gateway user creation fails")
- Pod destroy deletes the gateway user + Secret + DB row, and tolerates already-missing resources — ✓ (test "teardown deprovisions SFTP credentials")
- Teardown succeeds even when the SFTPGo gateway is unreachable (gateway-user delete logged + swallowed; DB row still deleted so the FK clears) — ✓ (test "teardown tolerates SFTP gateway unavailability")
- Existing pod deploy/teardown test suite stays green — ✓ (713 tests, 0 failures; the existing "deploy with sftp_enabled creates sftpgo Service" test updated to mock the now-invoked SFTPGo + `app-sftp-creds` Secret)
- `mix precommit` clean (compile + lint.ci + dialyzer + test) — ✓; coverage **96.4%** (up from 96.27% baseline)
- No `types.ts` regen needed (no public Ash attribute changes; the new `:create_on_deploy` action has no JSON:API route). No migration (no schema changes; the recurring `pods` nullable drift was discarded per AGENTS.md).

## References
- Parent epic: `fluxvale-vfz`
- Supersedes: `fluxvale-vfz.4`
- Depends on: `fluxvale-vfz.10` (PR #317 — `SftpCredentialOperations` + actions/routes)
- Predecessor (sidecar admin): `fluxvale-vfz.12` (PR #325 — `maybe_create_sftp_admin_secret`)
- Blocks: `fluxvale-vfz.6` (closeout), `fluxvale-vfz.14` (sideuser needs creds wired)
- Deploy pipeline: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:706,907` (`perform_k8s_deploy` → `deploy_k8s_resources`)
- Teardown pipeline: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:741,958` (`perform_k8s_teardown` → `teardown_k8s_resources`)
- Operations module: `apps/platform/lib/flux_vale/domains/infrastructure/resources/sftp_credential/operations.ex`
- SftpCredential resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/sftp_credential.ex`
- FK migration: `apps/platform/priv/repo/migrations/20260723005325_add_sftp_credentials.exs:23` (RESTRICT)

## Completion
- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Implementation started:** 2026-08-06
- **Closed at:** 2026-08-06
- **Merged via:** PR #332
- **Outcome:** Wired SFTP credential provisioning into the pod deploy path (gateway user + `app-sftp-creds` Secret + `SftpCredential` row, idempotent) and teardown path (best-effort deprovision, resilient to gateway outages, RESTRICT FK cleared via `Repo`). Unblocks vfz.14 (sideuser) and vfz.6 (closeout).
