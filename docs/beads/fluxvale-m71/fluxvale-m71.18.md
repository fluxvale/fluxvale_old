# beads Task: m71.18 — CloudNativePG Backups to Cloudflare R2

## Goal

Create CloudNativePG `ScheduledBackup` resources for both staging and production clusters, verify WAL archiving to Cloudflare R2 is operational, and document the restore procedure.

## Context

This is Task 2.6c of the Server Provisioning epic (m71). It follows the PostgreSQL cluster creation (m71.15, closed) which already configured the `Cluster` resources with R2 destination and retention policy. However, the `ScheduledBackup` resources that actually trigger base backups were **not created** — the `cluster.yaml.j2` template only has the `backup.barmanObjectStore` section (which enables WAL archiving) but lacks the `ScheduledBackup` CRD needed for scheduled base backups.

The `postgresql_clusters` role already:
- Retrieves R2 credentials from Bitwarden/fnox
- Creates `r2-credentials` secrets in both namespaces
- Applies `Cluster` manifests with `backup.barmanObjectStore` configured
- Has `backup.schedule` in `defaults/main.yml` (unused)

What is missing:
- `ScheduledBackup` resources for staging and production
- Verification that WAL archiving and base backups actually work
- Restore procedure documentation

## Decisions

- **Same role, new template**: Add `scheduledbackup.yaml.j2` to the existing `postgresql_clusters` role rather than creating a new role. Backup scheduling is inherently part of cluster configuration.
- **Reuse defaults**: The existing `backup.schedule` and `backup.retention_policy` fields in `defaults/main.yml` will be consumed by both the `Cluster` template (retention) and the new `ScheduledBackup` template (schedule).
- **WAL archiving is automatic**: When `backup.barmanObjectStore` is present in the `Cluster` spec, CloudNativePG automatically enables WAL archiving to the same destination. No extra configuration needed — but we must verify it.
- **Backup verification as Ansible tasks**: Add post-apply verification tasks that check:
  - `ScheduledBackup` resource exists and is `scheduled`
  - WAL archiving status on the cluster (`kubectl get cluster -o yaml` shows `status.conditions`)
- **Restore docs in `docs/infra/`**: Create `docs/infra/postgresql-restore.md` with on-demand backup and point-in-time recovery (PITR) procedures using `cnpg` plugin or `kubectl`.
- **No live server execution without permission**: This task creates manifests and docs. Any execution on the live Netcup server requires explicit permission per AGENTS.md.
- **No changes to existing Cluster manifests**: The `Cluster` resources already have the correct `backup.barmanObjectStore` config. We only add `ScheduledBackup` and verification.
- **`backupOwnerReference: self`**: The ScheduledBackup owns itself so that deleting the backup CR also cleans up the underlying Backup object.
- **`immediate: false`**: We do not trigger a backup immediately on creation; the cron schedule handles the first backup.

## References

- Parent epic: `fluxvale-m71`
- Preceded by: `fluxvale-m71.15` (PostgreSQL Clusters — closed)
- CloudNativePG ScheduledBackup docs: https://cloudnative-pg.io/documentation/1.24/backup/
- CloudNativePG Backup CRD: https://cloudnative-pg.io/documentation/1.24/backup_v1/
- CloudNativePG Recovery docs: https://cloudnative-pg.io/documentation/1.24/recovery/
- Existing role: `infra/ansible/roles/postgresql_clusters/`
- Server provisioning doc: `docs/infra/server-provisioning.md`

## Validation

- **Ansible syntax**: `ansible-lint roles/postgresql_clusters/` — **PASSED** (0 failures, 0 warnings)
- **Template rendering**: Verified valid YAML via `ansible-playbook --check` (dry-run)
- **CI checks**: `infra-ci.yml` `lint-ansible` job — **PASSED**
- **Live server execution** (Netcup 159.195.151.119) — **PASSED**:
  - `kubectl get scheduledbackup -n fluxvale-staging`:
    ```
    NAME                         AGE   CLUSTER               LAST BACKUP
    fluxvale-staging-db-backup   55s   fluxvale-staging-db
    ```
  - `kubectl get scheduledbackup -n fluxvale-production`:
    ```
    NAME                            AGE   CLUSTER                  LAST BACKUP
    fluxvale-production-db-backup   49s   fluxvale-production-db   35s
    ```
  - `kubectl get backup -n fluxvale-production`:
    ```
    NAME                                           AGE   CLUSTER                  METHOD              PHASE       ERROR
    fluxvale-production-db-backup-20260522030300   35s   fluxvale-production-db   barmanObjectStore   completed
    ```
  - WAL archiving health:
    - `fluxvale-staging-db`: `ContinuousArchiving` = `True`
    - `fluxvale-production-db`: `ContinuousArchiving` = `True`

## Completion

- **Status:** Live Server Tested — Ready for Merge
- **Claimed at:** 2026-05-21
- **Closed at:** _(pending)_
- **Merged via:** _(pending)_
- **Outcome:** Added CloudNativePG `ScheduledBackup` resources with DRY loop-based task files, WAL archiving verification with retries, and `docs/infra/postgresql-restore.md` with restore/PITR procedures. Executed live on Netcup server — production backup completed successfully to Cloudflare R2, WAL archiving healthy on both clusters.
