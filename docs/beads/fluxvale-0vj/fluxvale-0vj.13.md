# beads Task: 0vj.13 — Fix Authentik OIDC Routing

## Goal

Fix the Authentik OIDC authentication flow that was returning 404 on staging.fluxvale.com and fluxvale.com.

## Context

Epic 0vj (Unified Auth with Authentik OIDC) was at 91% completion (11/12 subtasks done), but the end-to-end flow was broken. Visiting staging.fluxvale.com or fluxvale.com redirected to `/login` → `/auth/user/authentik` → 404.

Root cause: the Traefik IngressRoutes only routed `/api/` paths to the Phoenix backend. All other traffic (including `/auth/`) went to the React SPA via nginx, which returned `index.html` via SPA fallback. React Router had no route for `/auth/user/authentik` and rendered the 404 page.

Secondary issues included mismatched Authentik `allowed_redirect_uris` and missing Vite dev proxy configuration.

## Decisions

1. **Added `/auth/` PathPrefix routes** to both staging and production Traefik IngressRoutes, placed between the `/api/` rule and the catch-all rule. Traefik matches by specificity (longer PathPrefix first), so the catch-all still handles everything else.

2. **Added `fluxvale.com` bare domain routing** to the production IngressRoute. Previously only `www.fluxvale.com` was matched. The comment said "canonical redirect handled by Cloudflare" but Cloudflare wasn't performing this redirect, causing bare domain access to fail.

3. **Fixed Authentik `allowed_redirect_uris`** from `/api/auth/callback` to `/auth/user/authentik/callback`. AshAuthentication constructs the callback path from the mount point (`/auth`) + resource name (`user`) + strategy name (`authentik`) + `/callback`. The redirect_uri config in Phoenix (`https://staging.fluxvale.com/auth`) is correct as the base — AshAuthentication appends the full strategy path.

4. **Added `/auth` proxy to Vite dev config** so the Authentik flow can be tested locally without `VITE_AUTH_MODE=dev`.

## Files Changed

- `infra/flux/staging/ingressroute.yaml` — Added `/auth/` route to `fluxvale-platform`
- `infra/flux/production/ingressroute.yaml` — Added `/auth/` route + bare domain routing
- `infra/opentofu/authentik/main.tf` — Fixed `allowed_redirect_uris` for staging and production
- `apps/web/vite.config.ts` — Added `/auth` proxy to Phoenix backend

## Deployment Notes

- Traefik IngressRoutes sync via FluxCD (auto-deploy on merge)
- Authentik redirect URIs require `tofu apply` in `infra/opentofu/authentik/`
- Vite proxy takes effect on next `npm run dev`

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-10
- **Merged via:** PR #131
- **Outcome:** Fixed 4 issues blocking Authentik OIDC auth: added /auth/ routes to Traefik IngressRoutes (staging + production), fixed Authentik allowed_redirect_uris, added fluxvale.com bare domain routing, and added /auth Vite dev proxy. Authentik redirect URIs applied via tofu apply.

## Reference

- Parent epic: `fluxvale-0vj`
- Phoenix auth router: `apps/platform/lib/flux_vale_web/router.ex:49-53`
- AshAuthentication OIDC strategy: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex:30-39`
- Authentik IngressRoute: `infra/kubernetes/identity/ingressroute-authentik.yaml`
