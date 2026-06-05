# PostgreSQL Restore Procedures

This document covers backup and restore operations for the FluxVale PostgreSQL clusters managed by CloudNativePG on our k3s clusters.

## Overview

- **Staging cluster**: `fluxvale-staging-db` in namespace `fluxvale-staging`
- **Production cluster**: `fluxvale-production-db` in namespace `fluxvale-production`
- **Backup destination**: Cloudflare R2 (S3-compatible object storage)
- **Base backup schedule**: Daily at 02:00 UTC (staging), 03:00 UTC (production)
- **WAL archiving**: Continuous (enabled automatically by CloudNativePG)
- **Retention**: 6 days (staging), 7 days (production + authentik)

## Prerequisites

- `kubectl` configured with the k3s kubeconfig (`/etc/rancher/k3s/k3s.yaml`)
- `cnpg` plugin installed (optional but recommended for advanced operations)

## Checking Backup Status

### List ScheduledBackups

```bash
kubectl get scheduledbackup -n fluxvale-staging
kubectl get scheduledbackup -n fluxvale-production
```

### List Completed Backups

```bash
kubectl get backup -n fluxvale-staging
kubectl get backup -n fluxvale-production
```

### Check WAL Archiving Health

```bash
kubectl get cluster fluxvale-staging-db -n fluxvale-staging -o yaml | grep -A 5 conditions
kubectl get cluster fluxvale-production-db -n fluxvale-production -o yaml | grep -A 5 conditions
```

Look for `ContinuousArchiving` condition with `status: "True"`.

## On-Demand Backup

Trigger a one-time backup immediately:

```bash
# Staging
cat <<EOF | kubectl apply -f -
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata:
  name: fluxvale-staging-db-manual-$(date +%s)
  namespace: fluxvale-staging
spec:
  cluster:
    name: fluxvale-staging-db
EOF

# Production
cat <<EOF | kubectl apply -f -
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata:
  name: fluxvale-production-db-manual-$(date +%s)
  namespace: fluxvale-production
spec:
  cluster:
    name: fluxvale-production-db
EOF
```

Monitor the backup:

```bash
kubectl get backup -n fluxvale-staging -w
kubectl get backup -n fluxvale-production -w
```

## Restore from Backup (Same Namespace)

To restore a cluster in-place (destructive — replaces the existing cluster):

```bash
# Example: restore staging to the most recent backup
cat <<EOF | kubectl apply -f -
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: fluxvale-staging-db
  namespace: fluxvale-staging
spec:
  instances: 1
  imageName: ghcr.io/cloudnative-pg/postgresql:16
  storage:
    size: 10Gi
  bootstrap:
    recovery:
      source: fluxvale-staging-db
      backup:
        name: <backup-name>  # Get from `kubectl get backup -n fluxvale-staging`
EOF
```

**Warning:** This replaces the existing cluster. The old PVCs must be deleted first if you want a clean restore:

```bash
kubectl delete cluster fluxvale-staging-db -n fluxvale-staging
kubectl delete pvc -n fluxvale-staging -l cnpg.io/cluster=fluxvale-staging-db
```

## Point-in-Time Recovery (PITR)

Restore to a specific timestamp using WAL archives:

```bash
# Example: restore staging to 2026-05-20 12:00:00 UTC
cat <<EOF | kubectl apply -f -
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: fluxvale-staging-db
  namespace: fluxvale-staging
spec:
  instances: 1
  imageName: ghcr.io/cloudnative-pg/postgresql:16
  storage:
    size: 10Gi
  bootstrap:
    recovery:
      source: fluxvale-staging-db
      recoveryTarget:
        targetTime: "2026-05-20 12:00:00 UTC"
EOF
```

## Restore to a New Cluster (Non-Destructive)

If you need to inspect data without touching the running cluster, create a new cluster from backup:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: fluxvale-staging-db-restore
  namespace: fluxvale-staging
spec:
  instances: 1
  imageName: ghcr.io/cloudnative-pg/postgresql:16
  storage:
    size: 10Gi
  bootstrap:
    recovery:
      source: fluxvale-staging-db
      backup:
        name: <backup-name>
EOF
```

Connect to the restored cluster using the auto-generated secret:

```bash
kubectl get secret fluxvale-staging-db-restore-app -n fluxvale-staging -o jsonpath='{.data.uri}' | base64 -d
```

## R2 Bucket Inspection

You can list backup objects directly in R2 using `rclone` or the S3 API:

```bash
# Using AWS CLI with R2 endpoint
export AWS_ACCESS_KEY_ID=<r2-access-key-id>
export AWS_SECRET_ACCESS_KEY=<r2-secret-access-key>
export AWS_ENDPOINT_URL=https://<account-id>.r2.cloudflarestorage.com

aws s3 ls s3://fluxvale-staging-backups/
aws s3 ls s3://fluxvale-production-backups/
```

## Emergency Contacts

- CloudNativePG docs: https://cloudnative-pg.io/documentation/1.24/
- Backup/Recovery docs: https://cloudnative-pg.io/documentation/1.24/backup/
- Recovery docs: https://cloudnative-pg.io/documentation/1.24/recovery/
