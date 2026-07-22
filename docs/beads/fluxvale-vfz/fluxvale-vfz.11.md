# fluxvale-vfz.11 — Wire SFTP creds into pod deploy/teardown lifecycle

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.10` · **Supersedes:** `fluxvale-vfz.4`

## Goal
Wire SFTP credential provisioning into the pod **deploy** path (auto-provision the gateway user + credential Secret when a `sftp_enabled` pod deploys) and the **teardown** path (delete both when the pod is destroyed). This is the **lifecycle integration** split out of the superseded `fluxvale-vfz.4` — the riskier diff against the heavily-tested deploy/teardown pipelines, isolated for focused review.

## Context
Second sub-task of the credential split (replaces `fluxvale-vfz.4`). Consumes the Ash actions and `SftpGo`/`Secret` call patterns landed in `fluxvale-vfz.10`. The deploy path already creates the `sftpgo` Service (`pod.ex:769,899` `maybe_create_sftp_service`); this task adds the gateway-user + cred-Secret provisioning alongside it. The teardown path already deletes the `sftpgo` Service (`pod.ex:819`); this task adds the gateway-user + cred-Secret deletion alongside it.

## Decisions
- **Deploy path:** alongside `maybe_create_sftp_service` (`pod.ex:899`), call `SftpGo.create_user/2` (gateway user) + `Secret.create/4` (cred Secret `app-sftp-creds`). Gate on `sftp_enabled: true AND storage_gb > 0`, matching the existing service-creation guard.
- **Teardown path:** alongside `safe_delete(Service, ..., "sftpgo")` (`pod.ex:819`), add `SftpGo.delete_user/2` + `safe_delete(Secret, ..., "app-sftp-creds")`. Must be resilient (best-effort delete; a missing user/Secret should not abort the rest of teardown).
- **Ordering:** provision creds BEFORE the deployment is marked ready; delete creds EARLY in teardown (before the namespace/Service is torn down, so the gateway user doesn't dangle pointing at a dead endpoint).
- **No AshOban trigger:** this wires into the EXISTING `:perform_deploy` change pipeline and the `:destroy` `before_action` teardown — no new trigger.

## Scope
**In scope:**
- Deploy-path edits in the `:perform_deploy`/deploy pipeline (`pod.ex:~763-775`)
- Teardown-path edits in the `:destroy` `before_action` (`pod.ex:~809-827`)
- Integration tests covering provision-on-deploy + delete-on-destroy
- The `ash.codegen` nullable-drift cleanup on `pods` documented in AGENTS.md, if it fires
- Regression check: existing deploy/teardown tests must not break

**Out of scope:**
- The Ash actions/routes themselves → `fluxvale-vfz.10`
- Sidecar manifest injection → `fluxvale-vfz.12`

## Validation
- A `sftp_enabled` pod deploy provisions the gateway user + cred Secret
- Pod destroy deletes the gateway user + cred Secret (and tolerates already-missing resources)
- Existing pod deploy/teardown test suite stays green (no regression on the 96.27% baseline)
- `mix precommit` clean

## References
- Parent epic: `fluxvale-vfz`
- Supersedes: `fluxvale-vfz.4`
- Depends on: `fluxvale-vfz.10` (actions + Secret/SftpGo call patterns)
- Blocks: `fluxvale-vfz.6` (closeout)
- Deploy pipeline: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:763-827`
- SftpGo client: `apps/platform/lib/flux_vale/clients/sftp_go.ex`
- K8s Secret client: `apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
