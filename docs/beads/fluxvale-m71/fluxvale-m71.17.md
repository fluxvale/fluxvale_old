# beads Task: m71.17 — GitOps Kustomization: Deploy Phoenix and React to Staging and Production

**Beads ID:** `fluxvale-m71.17`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** In Progress

## Goal

Create the Kubernetes manifests and Kustomize overlays that FluxCD reconciles to deploy the FluxVale platform (Phoenix API + React frontend) to the `fluxvale-staging` and `fluxvale-production` namespaces on the Netcup k3s cluster.

## Context

This is Task 2.9b of the Server Provisioning epic (m71). It follows:

- **m71.16** (closed) — CI workflows publish Docker images to GHCR and update image tags in `infra/flux/staging/kustomization.yaml` and `infra/flux/production/kustomization.yaml`.
- **m71.11** (closed) — Traefik IngressRoutes baseline exists with `web`/`websecure` (production) and `staging`/`stagingsecure` (staging) entrypoints.
- **8bu** (closed) — DNS resolves `www.fluxvale.com` and `staging.fluxvale.com` to the Netcup server via Cloudflare proxy on standard ports 80/443.
- **m71.13 / 5au** (closed) — cert-manager ClusterIssuers (`letsencrypt-staging`, `letsencrypt-production`) and wildcard certificate for `*.fluxvale.app` are in place.

**What already exists:**
- `infra/flux/staging/kustomization.yaml` — references `namespace.yaml`, has `images:` placeholders for platform + web
- `infra/flux/production/kustomization.yaml` — same structure with `v0.0.0-placeholder` tags
- `infra/flux/staging/namespace.yaml` and `infra/flux/production/namespace.yaml`
- CI workflows (`deploy-staging` in `ci.yml`, `deploy-production.yml`) that update image tags on push-to-main and release-published

**What is missing:**
- Deployment, Service, and IngressRoute manifests for Phoenix and React
- TLS Certificates for `www.fluxvale.com` and `staging.fluxvale.com`
- Kubernetes Secrets for runtime configuration (DB credentials, secret key base, etc.)
- Kustomization resources referencing the above

## Decisions

- **Kustomize base + overlay pattern**: Create a shared base in `infra/flux/base/apps/` containing the common Deployment and Service manifests. Environment-specific overlays (`staging/`, `production/`) add IngressRoutes, Certificates, Secrets, and replica/resource patches. This keeps manifests DRY while allowing per-environment differences.
- **Base deployments use bare image names**: The Deployment manifests reference `ghcr.io/fluxvale/fluxvale-platform` and `ghcr.io/fluxvale/fluxvale-web` without tags. Kustomize overlays inject tags via the existing `images:` field in each `kustomization.yaml`, which CI already updates.
- **IngressRoute entrypoints: `web` + `websecure` for both environments**: Although the baseline IngressRoutes use `staging`/`stagingsecure` for the staging namespace, Cloudflare proxies `staging.fluxvale.com` on standard 80/443 ports. The app IngressRoutes will use `web`/`websecure` entrypoints and differentiate traffic by `Host` header. This matches the DNS validation from 8bu where `https://staging.fluxvale.com` resolves through Cloudflare on 443.
- **Path-based API routing**: `www.fluxvale.com/api/*` and `staging.fluxvale.com/api/*` route to the Phoenix service. All other paths route to the React SPA. The `PathPrefix(`/api/`)` rule has a longer string and therefore higher default Traefik priority than the catch-all `Host(...)` rule, ensuring API requests are not swallowed by the frontend route.
- **Certificates via cert-manager**: Add `Certificate` resources in each overlay:
  - Production: `www.fluxvale.com` (and `fluxvale.com` as SAN) using `letsencrypt-production`
  - Staging: `staging.fluxvale.com` using `letsencrypt-production` (we use the production issuer for staging too to avoid untrusted-certificate browser warnings during validation)
- **Secrets managed by fnox/Bitwarden (out-of-band from GitOps)**: Kubernetes Secrets (`fluxvale-platform-secrets`) are **not** committed to Git. Instead, the `fnox` Ansible role retrieves `SECRET_KEY_BASE` and `DATABASE_URL` from Bitwarden Secrets Manager and creates the Secret directly on the cluster during bootstrap. This avoids any risk of credential leakage in Git while keeping secrets declarative and reproducible. The `fnox` role was extended with a new `fnox_app_secrets` variable and a multi-key Secret creation task to support this pattern. Non-sensitive configuration (`POOL_SIZE`) is kept as a plain `env` value in the Deployment manifest.
- **Replicas**: Production = 2 (for rolling-update safety), Staging = 1. Base Deployments declare `replicas: 1` so the production patch uses `op: replace` rather than `op: add` — this makes the base self-describing and the patch robust against future base changes.
- **Resource limits**:
  - Phoenix: 200m CPU request / 500m limit, 256Mi memory request / 512Mi limit
  - React: 50m CPU request / 100m limit, 64Mi memory request / 128Mi limit
- **Health checks**: Phoenix gets a `startupProbe`, `readinessProbe`, and `livenessProbe` all hitting `/api/health`. React (nginx) gets a `readinessProbe` and `livenessProbe` via TCP socket on port 80.
- **No PVC for platform apps**: Both Phoenix and React are stateless; the Phoenix DB is managed by CloudNativePG in a separate namespace. No `volumeMounts` or PVCs needed.
- **HTTP→HTTPS redirect**: Created a `redirect-https` Middleware that uses Traefik's `redirectScheme` to force HTTP→HTTPS. Referenced as the first middleware in all IngressRoute routes. This is a no-op for HTTPS traffic (Traefik detects the scheme) and redirects plain HTTP requests to HTTPS. No live server changes needed — FluxCD reconciles the new Middleware automatically.
- **Security headers middleware**: Created a `security-headers` Middleware with HSTS, CSP, X-Frame-Options, etc. A comment notes that CSP is intentionally restrictive and must be updated in the manifest if external assets are ever needed.
- **⚠️ Live server execution required**: These manifests will be committed to the repo and reconciled by FluxCD on the live Netcup server (159.195.151.119). The `fnox` role creates real Secrets during Ansible bootstrap; no manual patching is needed. Any execution against the live cluster (e.g., `kubectl apply`, `flux reconcile`, `helm upgrade`) requires explicit permission per AGENTS.md.

## References

- Parent epic: `fluxvale-m71`
- Preceded by: `fluxvale-m71.16` (CI Docker Images), `fluxvale-8bu` (DNS), `fluxvale-m71.11` (Traefik IngressRoutes), `fluxvale-m71.13` (cert-manager ClusterIssuers)
- Blocks: `fluxvale-0ag` (Task 2.9: FluxVale Deployment — acceptance criteria)
- CI workflows: `.github/workflows/ci.yml` (deploy-staging), `.github/workflows/deploy-production.yml`
- Existing kustomizations: `infra/flux/staging/kustomization.yaml`, `infra/flux/production/kustomization.yaml`
- Traefik values: `infra/helm/traefik/values-baremetal.yaml`
- cert-manager issuers: `infra/kubernetes/cert-manager/clusterissuer-*.yaml`
- DNS config: `docs/beads/fluxvale-m71/fluxvale-8bu.md`

## Validation

- `kustomize build infra/flux/staging/` produces valid YAML with no errors — **PASSED**
- `kustomize build infra/flux/production/` produces valid YAML with no errors — **PASSED**
- Deployments reference the correct image names (`ghcr.io/fluxvale/fluxvale-platform`, `ghcr.io/fluxvale/fluxvale-web`) so CI tag updates take effect — **VERIFIED**
- IngressRoutes use `web`/`websecure` entrypoints and match the correct Hosts — **VERIFIED**
- Certificates reference the correct ClusterIssuers and DNS names — **VERIFIED**
- CI checks pass (`infra-ci.yml` lint-k8s if triggered) — **PASSED** (GitHub Actions CI green on PR)
- Automated code review — **PASSED** (review-fluxcd-gitops skill, CODE_REVIEW_APPROVED after two fix rounds)
- Phoenix `/api/health` endpoint exists and responds with `{"status": "ok"}` — **VERIFIED** (new `HealthController` + test)
- React SPA nginx fallback (`try_files $uri $uri/ /index.html`) — **VERIFIED** (already present in `apps/web/nginx.conf`)
- `fnox` role creates multi-key `fluxvale-platform-secrets` in both `fluxvale-staging` and `fluxvale-production` namespaces — **VERIFIED** (new task + defaults added)
- No placeholder Secrets committed to Git — **VERIFIED** (`secrets.yaml` removed from both overlays)

**Fixes applied during automated review (round 1):**
1. Changed JSON patch `op: replace` to `op: add` for `/spec/replicas` (base Deployments didn't declare replicas)
2. Added `readinessProbe` to web Deployment (was missing, only had livenessProbe)
3. Created `security-headers` Middleware manifest in base to satisfy IngressRoute references

**Fixes applied during engineer review (round 2):**
1. Added `replicas: 1` to base Deployments and reverted production patch to `op: replace` for robustness
2. Added `startupProbe` to Phoenix Deployment (failureThreshold: 30, periodSeconds: 10 = 5 min grace period)
3. Added CSP comment in security-headers middleware documenting the restriction
4. Added `redirectTo: websecure` to Traefik `web` entrypoint in Helm values
5. Removed placeholder `secrets.yaml` manifests from Git; secrets now created by `fnox` role from Bitwarden SM
6. Created `HealthController` with `/api/health` endpoint and test
7. Extended `fnox` role with multi-key Secret creation task for app secrets (`SECRET_KEY_BASE`, `DATABASE_URL`)

## Completion

- **Status:** Ready for Engineer Review
- **Claimed at:** 2026-05-23
- **Closed at:** _(pending merge)_
- **Merged via:** PR #79
- **Outcome:** Created Kustomize base + overlay manifests for FluxCD GitOps deployment of Phoenix API and React SPA to staging and production namespaces. Includes Deployments, Services, IngressRoutes, Certificates, and security-headers Middleware. Secrets are managed out-of-band by the `fnox` Ansible role from Bitwarden SM. Production scaled to 2 replicas. All quality gates and automated review passed.
