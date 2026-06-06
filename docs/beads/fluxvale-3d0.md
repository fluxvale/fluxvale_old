# Fix Cloudflare R2 Storage Blowout — Hourly Backups Due to Cron Bug

**Issue:** fluxvale-3d0
**Status:** CLOSED
**Type:** task
**Priority:** P0
**Date:** 2026-06-05

## Goal

Fix Cloudflare R2 storage blowout (108.9GB → free tier) by correcting the hourly backup bug and reducing retention policies.

## Context

CloudNativePG v1.29.1 interprets 5-term cron expressions (e.g., `0 2 * * *`) with seconds, causing **24 backups/day** instead of 1. All clusters shared the same bucket root path (`/`), breaking Barman retention cleanup.

## Changes

### 1. Fixed Cron Bug
Updated to 6-term cron expressions with seconds:
- Staging: `0 0 2 * * *` (02:00 UTC daily)
- Production: `0 0 3 * * *` (03:00 UTC daily)
- Authentik: `0 0 4 * * *` (04:00 UTC daily)

### 2. Updated Retention Policies
- **Staging**: R2 backups disabled (data is ephemeral)
- **Production**: `2d` retention (was `7d`)
- **Authentik**: R2 backups disabled (reconstructable from config)

### 3. Fixed Bucket Paths
Each cluster now writes to its own subdirectory:
- Staging: `/staging/`
- Production: `/production/`
- Authentik: `/authentik/`

### 4. Templates Updated
- `cluster.yaml.j2`: Backup section now conditional (`{% if cluster.backup is defined %}`)
- `scheduledbackup.yaml.j2`: Entire resource now conditional
- `scheduled_backups.yml`: Skips clusters without backup config
- `verify_backups.yml`: Skips clusters without backup config

### 5. Documentation Updated
- `docs/infra/postgresql-restore.md`: Added cron format warnings
- `docs/infra/server-provisioning.md`: Added R2 free tier documentation

### 6. Cleanup Script Added
- `cleanup-old-paths.sh`: One-time R2 cleanup for old paths

## Decisions

- **Staging gets no R2 backups**: Data is ephemeral, local storage only
- **Authentik gets no R2 backups**: Identity data is reconstructable from config
- **Production gets 2-day retention**: Only off-site backup, keeping estimated usage under ~5-6 GB
- **6-term cron with seconds**: Required by CloudNativePG v1.29.1; 5-term expressions run hourly
- **Bucket paths must be cluster-specific**: Prevents Barman cross-cluster retention conflicts

## Verification

- Deleted old hourly base backups (20,580 files across 3 clusters)
- Deleted old WAL paths (fluxvale-staging-db/, fluxvale-production-db/, authentik-db/)
- Current R2 usage: **0 GB** (both buckets empty)
- Production cluster: retentionPolicy set to `2d`
- Staging/authentik clusters: No backup sections
- Only production ScheduledBackup remains (runs at 03:00 UTC)
- Applied live via Ansible to nuremberg server

## References

- PR: https://github.com/fluxvale/fluxvale/pull/118
- Branch: `3d0-fix-r2-storage-blowout`
- Files changed:
  - `infra/ansible/roles/postgresql_clusters/defaults/main.yml`
  - `infra/ansible/roles/postgresql_clusters/templates/cluster.yaml.j2`
  - `infra/ansible/roles/postgresql_clusters/templates/scheduledbackup.yaml.j2`
  - `infra/ansible/roles/postgresql_clusters/tasks/scheduled_backups.yml`
  - `infra/ansible/roles/postgresql_clusters/tasks/verify_backups.yml`
  - `infra/ansible/roles/postgresql_clusters/files/cleanup-old-paths.sh`
  - `docs/infra/postgresql-restore.md`
  - `docs/infra/server-provisioning.md`
  - `mise.toml` (added awscli, updated bws)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-05
- **Merged via:** PR #118
- **Outcome:** R2 storage blowout fixed. All buckets now empty (0 GB). Production has 2-day R2 retention, staging/authentik use local storage only. Cron bug corrected with 6-term expressions.

## Next Steps

- Monitor production R2 usage for first 2 days to confirm stays under ~5-6 GB
- Cloudflare dashboard will take 24-48 hours to reflect zero usage
- First production backup will run at 03:00 UTC tonight
- Consider upgrading CloudNativePG operator to v1.30+ to fix native cron parsing
