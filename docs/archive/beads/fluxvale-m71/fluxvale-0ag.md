# Task 2.9: FluxVale Deployment

**Beads ID:** `fluxvale-0ag`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Phoenix API and React frontend running on **prod and staging**, deployed via FluxCD. Customer pods run on the customer cluster, managed by Phoenix API.

**This is the final step** — requires Docker images to be built and pushed first.

## Docker Image Builds (CI/CD, separate from provisioning)

- [ ] Build and push Docker images (multi-stage) to GHCR:
  - `fluxvale-platform` (Phoenix API, Elixir/OTP release)
  - `fluxvale-web` (React SPA, nginx serve)
- [ ] GitHub Actions workflow for image builds on merge to `main`

## GitOps Deployment (managed by FluxCD, not Ansible)

- [x] Create K8s manifests in `infra/flux/staging/` and `production/` (Kustomize base + overlays):
  - `namespace.yaml`
  - `deployment-platform.yaml`
  - `deployment-web.yaml`
  - `service-platform.yaml`
  - `service-web.yaml`
  - `ingressroute.yaml`
  - `certificate.yaml`
  - ~~`secrets.yaml`~~ *(removed — secrets managed by `fnox` Ansible role from Bitwarden SM)*
- [x] Commit manifests to Git — FluxCD automatically reconciles

## K8s Client Update for Customer Cluster

- [ ] Update `FluxVale.Clients.K8s.Client` to connect to the customer-apps cluster
- [ ] Phoenix API creates/updates/destroys customer pods on k3s-customer via K8s client
- [ ] Store customer cluster kubeconfig as K8s Secret in prod cluster (or env var)

## Adding a New Region (e.g., Singapore)

1. Run Ansible playbook against the new server (same playbook, different inventory group)
2. `flux bootstrap git --path=infra/flux/singapore/prod/`
3. `flux bootstrap git --path=infra/flux/singapore/staging/`
4. Copy manifests, adjust domain names, commit — FluxCD deploys automatically

## Acceptance Criteria

- [ ] `kubectl get pods -n fluxvale-prod` shows all pods Running on prod cluster
- [ ] `https://fluxvale.com` loads the React frontend
- [ ] `https://fluxvale.com/api/...` reaches the Phoenix API
- [ ] `https://staging.fluxvale.com` loads the staging frontend
- [ ] Customer pods can be created via API and appear on k3s-customer
- [ ] Database connections work on both clusters
