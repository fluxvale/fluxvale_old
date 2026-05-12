# Task 2.5: cert-manager

**Beads ID:** `fluxvale-5au`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Automatic TLS certificates via Let's Encrypt + Cloudflare DNS challenge on **prod and staging**.

## Ansible Role: `helm-charts`

- [ ] Install cert-manager via Helm on both prod and staging clusters
- [ ] Create Cloudflare API token secret on both clusters
- [ ] Create ClusterIssuers:
  - `letsencrypt-prod` — production issuer
  - `letsencrypt-staging` — staging issuer (for testing)
- [ ] Use DNS-01 challenge via Cloudflare

## Acceptance Criteria

- [ ] `kubectl get clusterissuers` on both clusters shows issuers as Ready
- [ ] Can create a test Certificate resource and it gets issued
