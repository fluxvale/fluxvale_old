# fluxvale-vfz.14 — Provision sidecar internal sideuser (enables end-to-end SFTP transfer)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.12` · **Blocks:** `fluxvale-vfz.6`

## Goal
Provision the sidecar-internal `sideuser` account on each pod's SFTPGo sidecar so the shared
gateway's `sftpfs` backend can connect to the pod's `/data` PVC. Without this, end-to-end SFTP
transfer fails: the gateway presents `sideuser` credentials, but no such account exists on the
sidecar.

## Context
Discovered during `fluxvale-vfz.12` planning (2026-08-06). `SftpGo.build_sidecar_user/1`
(`apps/platform/lib/flux_vale/clients/sftp_go.ex:127`) exists and is unit-tested
(`sftp_go_test.exs:180`) but is **never called** from the real provisioning flow.
`SftpCredentialOperations.provision/1` (`operations.ex:30`) only creates the *gateway* user +
writes the `app-sftp-creds` Secret. vfz.12 makes the sidecar's admin API *reachable* via env
injection; this task *uses* that reachable admin to POST `sideuser`.

## Scope (to be refined at planning)
- A sidecar-admin client: the current `sftp_go.ex` client is gateway-only (`base_url` →
  `sftpgo-gateway.platform.svc:8080`). Needs a client pointed at the sidecar's admin API
  (`sftpgo.app-<id8>.svc:8080`), authenticated with the shared admin password from the
  `sftpgo-sidecar-admin` Secret vfz.12 creates.
- POST `sideuser` (payload from `build_sidecar_user/1`) using the `sidecar_password` already
  stored in the `app-sftp-creds` Secret, during the `enable` provision flow.
- Delete `sideuser` on `disable`/teardown (best-effort, tolerant of already-missing).
- Decide whether this folds into vfz.11's deploy/teardown lifecycle wiring or stays in
  `SftpCredentialOperations`.

## Validation
- Enabling SFTP on a pod creates `sideuser` on that pod's sidecar; the gateway can then
  SFTP-transfer files into `/data`.

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.12` (sidecar admin must be reachable first)
- Blocks: `fluxvale-vfz.6` (bulk-transfer closeout needs sideuser)
- Related: `fluxvale-vfz.11` (gateway-user lifecycle), `fluxvale-vfz.10` (credential API)
- Client: `apps/platform/lib/flux_vale/clients/sftp_go.ex`
- Provisioning: `apps/platform/lib/flux_vale/domains/infrastructure/resources/sftp_credential/operations.ex:30`

## Completion
- **Status:** Pending (not yet claimed; blocked by `fluxvale-vfz.12`)
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
