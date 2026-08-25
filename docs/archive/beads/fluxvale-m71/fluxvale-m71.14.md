# beads Task: m71.14 — CloudNativePG Operator

## Goal

Create an Ansible role (`infra/ansible/roles/cloudnativepg/`) that installs the CloudNativePG operator via Helm on the k3s cluster, enabling declarative PostgreSQL cluster management.

## Context

This is Task 2.6a of the Server Provisioning epic (m71). It follows cert-manager and Let's Encrypt ClusterIssuers (m71.12, m71.13) and precedes PostgreSQL cluster creation (m71.15) and R2 backup configuration (m71.18). The operator must be installed and running before any `Cluster` custom resources can be created.

Current state:
- k3s is installed and running on the Netcup server (m71.5)
- FluxCD is installed with GitOps bootstrap active (m71.8, m71.9)
- Traefik is serving HTTP/HTTPS (m71.10, m71.11)
- cert-manager and Let's Encrypt ClusterIssuers are operational (m71.12, m71.13)
- The `platform` namespace exists and hosts platform services
- No CloudNativePG resources exist yet

Key considerations:
- CloudNativePG is installed via an official Helm chart maintained by EDB
- The operator runs in a dedicated namespace (conventionally `cnpg-system` or `platform`)
- Installing the operator only deploys the controller and webhook; no databases are created yet (deferred to m71.15)
- The operator requires cert-manager to be running (it uses cert-manager for webhook TLS in some configurations, though it can also self-manage certs)

## Decisions

- **Separate role**: Create `infra/ansible/roles/cloudnativepg/` following the pattern of m71.10 (traefik), m71.12 (cert_manager), and m71.8 (fluxcd).
- **Helm installation**: Use the official CloudNativePG Helm chart (https://cloudnative-pg.github.io/charts/).
- **Pinned version**: Chart `0.28.2` (appVersion `1.29.1`) — latest stable at time of implementation.
- **Namespace**: `platform` namespace (confirmed by user). Keeps platform operators consolidated alongside cert-manager, Traefik, and FluxCD.
- **No values file needed initially**: CloudNativePG's default Helm values are reasonable for a single-node cluster. Values file deferred to monitoring/resource tuning if needed later.
- **Idempotency**: Helm `upgrade --install` is naturally idempotent. Role verifies CRD presence and operator pod health.
- **Verification**: After install, verify:
  - `kubectl get crd | grep postgresql` shows CloudNativePG CRDs (`clusters.postgresql.cnpg.io`, etc.)
  - `kubectl get pods -n platform -l app.kubernetes.io/name=cloudnative-pg` shows Running pods
  - No CrashLoopBackOff or Pending pods
- **Bootstrap integration**: Added `cloudnativepg` role to `playbooks/bootstrap.yml` after `cert_manager_issuers`.
- **⚠️ Live server execution required**: This role will be executed against the live Netcup server (159.195.151.119). Installing the operator is non-destructive (it only deploys controllers), but we must ask for explicit permission before running the playbook.

## References

- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.5` (k3s), `fluxvale-m71.8` (FluxCD), `fluxvale-m71.12` (cert-manager)
- Blocks: `fluxvale-m71.15` (PostgreSQL Clusters), `fluxvale-m71.18` (R2 Backups)
- CloudNativePG Helm chart docs: https://cloudnative-pg.io/documentation/current/installation/upgrade/
- CloudNativePG CRD reference: https://cloudnative-pg.io/documentation/current/api_reference/
- cert_manager role pattern: `infra/ansible/roles/cert_manager/`
- traefik role pattern: `infra/ansible/roles/traefik/`

## Validation

Executed on live Netcup server (159.195.151.119) on 2026-05-21:

- **Ansible run:** `changed=3` (Helm repo add, Helm repo update, Helm install), `failed=0`
- **Helm release:**
  ```
  NAME           NAMESPACE  REVISION  STATUS    CHART                  APP VERSION
  cloudnative-pg platform   1         deployed  cloudnative-pg-0.28.2  1.29.1
  ```
- **CloudNativePG pod:**
  ```
  NAME                              READY   STATUS    RESTARTS   AGE
  cloudnative-pg-6d5fb79dcc-8wjxt   1/1     Running   0          ~30s
  ```
- **CloudNativePG CRDs (10 total):**
  ```
  backups.postgresql.cnpg.io
  clusterimagecatalogs.postgresql.cnpg.io
  clusters.postgresql.cnpg.io
  databases.postgresql.cnpg.io
  failoverquorums.postgresql.cnpg.io
  imagecatalogs.postgresql.cnpg.io
  poolers.postgresql.cnpg.io
  publications.postgresql.cnpg.io
  scheduledbackups.postgresql.cnpg.io
  subscriptions.postgresql.cnpg.io
  ```
- **All acceptance criteria met:**
  - Helm release installed in `platform` namespace
  - Operator pod Running (1/1)
  - All 10 CloudNativePG CRDs present

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-21
- **Closed at:** 2026-05-21
- **Merged via:** _(pending — PR #71)_
- **Outcome:** Created `infra/ansible/roles/cloudnativepg/` with idempotent Helm installation of CloudNativePG v0.28.2 (appVersion 1.29.1) in `platform` namespace. Validated live — pod Running, all 10 CRDs present.

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-21
- **Closed at:** _(pending)_
- **Merged via:** _(pending)_
- **Outcome:** _(pending)_
