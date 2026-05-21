# beads Task: m71.15 — PostgreSQL Clusters (Staging and Production)

## Goal

Create CloudNativePG `Cluster` resources for `fluxvale-staging` and `fluxvale-production` databases, with automated backups to Cloudflare R2, managed via an Ansible role integrated into the bootstrap playbook.

## Context

This is Task 2.6b of the Server Provisioning epic (m71). It follows the CloudNativePG operator installation (m71.14, now closed) and precedes the CI Docker Images task (m71.16) and FluxVale Deployment (m71.17). The Phoenix backend requires PostgreSQL in both `fluxvale-staging` and `fluxvale-production` namespaces before it can be deployed.

The server is a single-node k3s cluster on Netcup RS 2000 G12. Staging and production are logically separated by Kubernetes namespaces:
- `fluxvale-staging` — staging control plane (Phoenix API, test DB)
- `fluxvale-production` — production control plane (Phoenix API, prod DB)

CloudNativePG operator is already installed in the `platform` namespace and provides the `clusters.postgresql.cnpg.io` CRD.

## Decisions

- **Ansible role (`postgresql_clusters`)**: Following the pattern of `cloudnativepg`, `cert_manager`, and `traefik`. The bootstrap playbook creates all platform resources via Ansible roles. FluxCD will manage continuous sync for app deployments, but initial platform database provisioning happens during bootstrap.
- **One `Cluster` per environment**: `fluxvale-staging` namespace gets `fluxvale-staging-db`, `fluxvale-production` namespace gets `fluxvale-production-db`.
- **Single instance per cluster (MVP)**: The Netcup server has 512 GB NVMe and 16 GB RAM. For MVP, each cluster runs 1 primary instance. HA (3 instances with streaming replication) is post-launch scope.
- **Storage**: 10 Gi per cluster via the default `local-path` StorageClass provided by k3s. This is sufficient for MVP and can be expanded later.
- **Credentials managed by CloudNativePG**: The operator automatically creates a `app` user and stores credentials in a K8s secret (`<cluster-name>-app`). We will additionally create a `database-url` secret in the respective namespace that Phoenix can consume, formatted as a PostgreSQL connection string. This secret will be created by the `fnox` role or the new `postgresql_clusters` role using the auto-generated credentials.
- **Backups to Cloudflare R2**: CloudNativePG supports S3-compatible object storage. R2 provides a free 10 GB tier with zero egress fees, making it ideal for database backups. Backup configuration includes:
  - Full backup every 24 hours
  - WAL archiving for point-in-time recovery
  - Retention: 7 days (MVP)
- **R2 buckets**: One bucket per environment — `fluxvale-staging-backups` and `fluxvale-production-backups`. These must be created manually via the Cloudflare dashboard (or API) before running the Ansible playbook. Ansible cannot create R2 buckets.
- **No customer data backups**: Following the Pikapods model, customer app data backups are the customer's responsibility. These buckets only hold the FluxVale platform PostgreSQL backups (`fluxvale_staging` and `fluxvale_production` databases).
- **R2 free tier**: 10 GB-month/month is a **standing quota** — you can store up to 10 GB at any given time for free. It is not a monthly upload allowance. Platform backups are expected to stay under 2 GB total for years, so we will remain on the free tier indefinitely.
- **R2 credentials**: Stored in Bitwarden Secrets Manager and retrieved via fnox during Ansible bootstrap. The credentials needed per environment:
  - `R2_ACCESS_KEY_ID` — S3-compatible access key
  - `R2_SECRET_ACCESS_KEY` — S3-compatible secret key
  - `R2_ACCOUNT_ID` — Cloudflare account ID (used in endpoint `https://<account-id>.r2.cloudflarestorage.com`)
  - `R2_ENDPOINT` — full endpoint URL
  - `R2_BUCKET_NAME` — bucket name
  These do not exist in Bitwarden yet and must be created/added manually as a prerequisite.
- **Backup secret placement**: The R2 credentials secret will live in the same namespace as the Cluster (staging or production) so CloudNativePG can reference it via `backup.barmanObjectStore.s3Credentials`.
- **PostgreSQL version**: 16 (latest stable, well-tested with CloudNativePG 0.28.2).
- **Database names**: `fluxvale_staging` (staging), `fluxvale_production` (production).
- **Resource limits**: 500m CPU / 1Gi memory requests, 1000m CPU / 2Gi memory limits per instance. These are conservative for a 16 GB server shared with the Phoenix API and customer apps.
- **R2 prerequisite**: R2 buckets and credentials must be created manually before running the playbook. This is a documented prerequisite, not part of the Ansible automation.
- **No live server execution yet**: This task is creating manifests and an Ansible role. Execution on the live Netcup server will require explicit permission per the AGENTS.md Live Server Execution Rule.

## References

- Parent epic: `fluxvale-m71`
- Preceded by: `fluxvale-m71.14` (CloudNativePG Operator — closed)
- Blocks: `fluxvale-m71.16` (CI Docker Images), `fluxvale-m71.17` (FluxVale Deployment)
- CloudNativePG Cluster CRD docs: https://cloudnative-pg.io/documentation/1.24/cluster_conf/
- CloudNativePG Backup docs: https://cloudnative-pg.io/documentation/1.24/backup/
- CloudNativePG S3 backup docs: https://cloudnative-pg.io/documentation/1.24/backup_barmanobjectstore/
- R2 S3-compatible API: https://developers.cloudflare.com/r2/api/s3/tokens/
- Existing roles:
  - `infra/ansible/roles/cloudnativepg/` — Operator installation
  - `infra/ansible/roles/fnox/` — Secret management pattern
  - `infra/ansible/roles/namespaces/` — Namespace creation pattern
  - `infra/ansible/playbooks/bootstrap.yml` — Role ordering
- Architecture doc: `docs/infra/architecture.md`
- Server provisioning doc: `docs/infra/server-provisioning.md`

## Validation

- **Ansible syntax**: `ansible-lint roles/postgresql_clusters/` — **PASSED** (0 failures, 0 warnings)
- **Related roles lint**: `ansible-lint roles/cloudnativepg/ roles/fnox/ playbooks/bootstrap.yml` — **PASSED** (0 failures, 0 warnings)
- **K8s manifest syntax**: Template renders valid YAML via `ansible.builtin.template`
- **Manual verification on server** (executed live with permission):
  - ✅ `kubectl get cluster -A` shows both clusters in healthy state:
    - `fluxvale-staging-db` — 1 instance, READY, Cluster in healthy state
    - `fluxvale-production-db` — 1 instance, READY, Cluster in healthy state
  - ✅ `kubectl get pods -n fluxvale-staging` shows `fluxvale-staging-db-1` in `Running`
  - ✅ `kubectl get secret -n fluxvale-staging` shows `fluxvale-staging-db-app`, `database-url`, `r2-credentials`
  - ✅ `kubectl get secret -n fluxvale-production` shows `fluxvale-production-db-app`, `database-url`, `r2-credentials`
  - ✅ Playbook executed successfully: 20 tasks, 8 changed, 0 failed
- **CI checks**: `infra-ci.yml` `lint-ansible` job — **PASSED**

## Completion

- **Status:** Complete — Live Server Tested
- **Claimed at:** 2026-05-21
- **Closed at:** 2026-05-21
- **Merged via:** _(pending)_
- **Outcome:** Created `postgresql_clusters` Ansible role with CloudNativePG Cluster manifests, R2 backup configuration, and `database-url` secrets for Phoenix. Successfully executed on live Netcup server. Both staging and production clusters are healthy and running. Updated `fnox.toml`, `bootstrap.yml`, and `server-provisioning.md`.
