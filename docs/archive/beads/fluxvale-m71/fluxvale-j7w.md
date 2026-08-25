# Task 2.4: Traefik Ingress

**Beads ID:** `fluxvale-j7w`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Traefik installed via Helm on **prod and staging** clusters with appropriate values.

## Ansible Role: `helm-charts`

- [ ] Add Traefik Helm repo
- [ ] Install Traefik on k3s-prod with `infra/helm/traefik/values-cloud.yaml`
  - `service.type: NodePort` or `deployment.hostNetwork: true`
  - Ingress on standard ports :80/:443
- [ ] Install Traefik on k3s-staging with `infra/helm/traefik/values-staging.yaml`
  - `service.type: NodePort`
  - Ingress on alt ports :8080/:8443
- [ ] Verify: `curl http://<server-ip>` (prod) and `curl http://<server-ip>:8080` (staging) return Traefik 404

## Acceptance Criteria

- [ ] `curl http://<server-ip>` returns 404 (prod Traefik)
- [ ] `curl http://<server-ip>:8080` returns 404 (staging Traefik)
- [ ] Traefik dashboard accessible via port-forward on both clusters
