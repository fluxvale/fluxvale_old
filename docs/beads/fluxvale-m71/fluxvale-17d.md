# Task 2.6: CloudNativePG

**Beads ID:** `fluxvale-17d`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

PostgreSQL operator running on **prod and staging**, ready to provision databases.

## Ansible Role: `cloudnative-pg`

- [ ] Add CloudNativePG Helm repo and install operator on both clusters
- [ ] Create a `Cluster` resource on each:
  - 1 instance (single node, no HA yet)
  - Storage: 10 GiB from local NVMe (k3s local-path provisioner)
  - Database names: `fluxvale_prod`, `fluxvale_staging`
  - Automated backups to Cloudflare R2 — deferred to later ticket
- [ ] Verify: `kubectl get clusters -n fluxvale-system` shows PG clusters as Ready

## Acceptance Criteria

- [ ] PostgreSQL clusters running and healthy on both prod and staging
- [ ] Can connect to databases from within each cluster
- [ ] k3s `local-path` storage class available
