# beads Epic: nna — Unified Auth with Authentik OIDC

## Goal

Replace Phoenix magic link auth with Authentik as a centralized OIDC identity provider for all FluxVale services. Authentik handles credential storage, session management, MFA, brute-force protection, and self-service flows (signup, password reset, email verification). Phoenix becomes an OIDC client that consumes tokens. All platform services (FlagSmith, Grafana, etc.) point to Authentik for SSO.

## Context

FluxVale currently uses hand-rolled magic link authentication in Phoenix. This works but places the full auth maintenance burden on the platform team — password storage, session management, brute-force protection, and future features like MFA and social login all require custom implementation.

This epic is related to `fluxvale-wg2` (trunk-based development with FlagSmith) because FlagSmith needs OIDC for its admin panel. Rather than adding another ad-hoc auth solution, we consolidate on a single IdP.

**Why Authentik over alternatives:**
- **vs Pocket ID**: Pocket ID is passkey-only — too restrictive for a PaaS customer signup flow. Authentik supports passwords, passkeys, social login, and more.
- **vs Keycloak**: Authentik has a cleaner UX, better Docker/K8s story, and modern API. Keycloak is battle-tested but Java-heavy and complex to configure.
- **vs keeping magic links**: Magic links are user-friendly but don't scale to SSO across multiple services. Every new tool (FlagSmith, Grafana) needs its own auth integration.

**Why now:**
- FlagSmith deployment (`fluxvale-wg2.1`) needs OIDC
- Grafana deployment (`fluxvale-5yx`) needs OIDC
- Building it once avoids N separate auth integrations
- Local dev can bypass auth entirely (no Authentik needed locally)

**Current state:**

| Component | Status |
|---|---|
| Phoenix magic link auth | ✅ Working (sign in, verify, session cookies) |
| FlagSmith auth | ❌ Not deployed yet |
| Grafana auth | ❌ Not deployed yet |
| Authentik deployment | ❌ Not started |
| OIDC client in Phoenix | ❌ Not started |

## Subtasks

To be created as child beads issues:

### nna.1 — Deploy Authentik Infrastructure on K8s
**Goal:** Authentik running in the K8s cluster with PostgreSQL backend, Redis, and workers. Accessible via Traefik ingress at `id.fluxvale.com`.

- Write Helm values for Authentik (server, worker, Redis)
- Provision PostgreSQL database (or reuse existing platform DB)
- Configure Traefik IngressRoute at `id.fluxvale.com`
- Add DNS A record in Cloudflare: `id.fluxvale.com` → server IP
- Provision TLS certificate via cert-manager (not covered by `*.fluxvale.app` wildcard)
- Set up initial admin account
- Verify health endpoints and UI accessibility
- Resource budget: ~2GB RAM minimum (server + worker + Redis)

### nna.2 — Configure Authentik for FluxVale
**Goal:** Authentik configured with FluxVale-specific application, OIDC provider, user flows, and branding.

- Create FluxVale application in Authentik
- Configure OIDC provider (client ID, secret, redirect URIs)
- Set up user flows: signup, login, password reset, email verification
- Create user groups: `admins`, `customers` (for future RBAC)
- Configure email backend (SMTP) for verification emails
- Brand the login page with FluxVale styling

### nna.3 — Add OIDC Client Library and OAuth2 Routes to Phoenix
**Goal:** Phoenix has the OIDC client library and new OAuth2 authorize/callback endpoints. Magic links still work — this is additive only.

- Add OIDC client library (`oidcc` or `assent`) to Phoenix deps
- Add OAuth2 authorize endpoint (redirects to Authentik)
- Add OAuth2 callback endpoint (exchanges code for tokens)
- Store OIDC tokens in server-side session
- Add config for Authentik client ID, secret, and discovery URL
- Do NOT remove magic link routes yet

### nna.4 — Map OIDC Claims to User Resource
**Goal:** Users are created/looked up from OIDC claims on first login.

- Add `oidc_sub` attribute to `User` resource (maps to Authentik's `sub` claim)
- Create/update user from OIDC claims (email, name, sub) during callback
- Just-in-time user provisioning: create user on first OIDC login
- Lookup existing users by `oidc_sub` on subsequent logins

### nna.5 — Add Dev-Mode Auth Bypass
**Goal:** Local development works without Authentik running.

- Add a dev-only `POST /api/auth/dev-login` endpoint (only wired when `Mix.env() == :dev`)
- Phoenix sets HTTP-only session cookie with a hardcoded test user and returns user data
- No Authentik redirect needed — frontend calls this endpoint directly
- After login, all subsequent API calls work identically to production (same cookie-based session)
- The React app calls `/api/auth/dev-login` in dev instead of the OAuth2 authorize flow — everything else (auth context, API client, protected routes) is unchanged

### nna.6 — Switch Phoenix Auth to OIDC (Cutover)
**Goal:** Phoenix uses OIDC as its primary auth. Magic links are removed.

- Update auth plugs to validate OIDC tokens from session
- Remove magic link routes, controllers, and email logic
- Remove `Token` resource (magic link tokens)
- Clean up old session/cookie handling code
- Keep HTTP-only cookies for session, backed by OIDC tokens
- Update existing auth tests to work with new OIDC flow
- Add tests for OAuth2 callback, token validation, user provisioning

### nna.7 — Update React Login and Callback
**Goal:** Login page redirects to Authentik; callback page handles the OAuth2 redirect.

- Update login page to redirect to Phoenix's OAuth2 authorize endpoint
- Add OAuth2 callback page/component
- Handle auth errors (denied, expired) with user-facing messages
- Remove magic link form UI

### nna.8 — Update React Auth Context and API Client
**Goal:** Auth hooks, context, and API client work with the new OIDC-backed session.

- Update `useAuth` hook for new session flow
- Update auth context (user state, login/logout methods)
- Update API client to send credentials correctly with new cookies
- Ensure protected routes and redirects still work
- Add logout (clear session, redirect to Authentik logout)

## Decisions

### 1. Local Development Strategy
- **Dev-mode bypass**: Phoenix auto-authenticates a hardcoded test user when `Mix.env() == :dev`. No Authentik needed locally.
- Developers working on auth-specific features can run Authentik locally via Docker Compose if needed, but it's not required for day-to-day development.

### 2. Session Strategy
- **HTTP-only cookies** remain the primary session mechanism for the React SPA (no localStorage tokens, no API keys).
- `apps/web` sends `credentials: "include"` on every `fetch()` call — the browser includes the `_flux_vale_key` cookie automatically. This pattern does not change with Authentik.
- Phoenix reads `:user_id` from the encrypted session cookie → loads user → sets Ash actor. The OIDC migration only changes *how the cookie gets set* (OAuth2 callback instead of magic link verify), not the cookie-based session itself.
- This preserves the current security posture (XSS-safe session storage).

### 3. API Keys (Future — Out of Scope)
- The React SPA does not need API keys — session cookies handle all browser-based auth.
- API keys / personal access tokens are only needed for non-browser clients (CLI, scripts, CI/CD). This is a separate concern and not part of this epic.

### 4. Migration Path
- Cut over in one release rather than supporting dual auth. The user base is small enough that a clean migration is feasible.
- Existing magic link sessions will naturally expire; no forced logout needed.

### 5. Authentik Deployment Scope
- **Single instance** at `id.fluxvale.com` serves both staging and production, internal (admin) and external (customer) auth.
- No separate staging instance — Authentik's built-in multi-tenancy (applications) provides logical isolation between staging and production redirect URIs, groups, and policies.
- Different Authentik applications for different services (FluxVale, FlagSmith, Grafana), but one deployment.
- Resource isolation via K8s resource limits.
- Domain follows the `.com` = control plane convention (`.app` is for customer apps).

### 6. DNS and TLS for `id.fluxvale.com`
- `id.fluxvale.com` is not covered by the `*.fluxvale.app` wildcard cert.
- Cert-manager issues a dedicated certificate via HTTP-01 or DNS-01 challenge.
- Cloudflare DNS needs an A record: `id` → Netcup server IP (same pattern as other control plane subdomains).
- If using DNS-01 challenge, the existing Cloudflare API token (already configured for cert-manager) can be reused.

### 7. Email for Authentik
- Authentik needs an SMTP server for verification emails. Options:
  - Use the same email provider as Phoenix currently uses
  - Configure Authentik to use it directly via SMTP

### 8. No Dogfooding — Authentik is Platform Infrastructure
- Authentik is deployed and managed as platform infrastructure, not as a catalog app.
- Customers who want lightweight auth for their self-hosted apps are better served by **TinyAuth** (single Go binary, native Traefik forward auth, OAuth/GitHub/Google login, practically zero resources) — strong future catalog offering.
- **Pocket ID** (passkey-based OIDC) is another potential catalog app for customers who want simpler, passkey-only auth.
- Authentik stays out of the catalog to keep the separation clear: Authentik is the platform's IdP, not a customer-deployable service.

## Open Questions

1. ~~Should Authentik run on the same K8s cluster as the platform, or a separate one?~~ **Decided: same cluster, different namespace.**
2. ~~Should we use the Authentik Helm chart or Docker Compose via K8s?~~ **Decided: Helm chart.**
3. ~~What domain for Authentik?~~ **Decided: `id.fluxvale.com`** (control plane convention).
4. ~~Should customer signup be open or invite-only initially?~~ **Decided: open.** Will refine when billing work starts.
5. ~~Do we need to support social login (Google, GitHub) at launch, or is email/password sufficient?~~ **Decided: Google OAuth + email/password.**
6. ~~Should we keep magic link as an option alongside password auth, or fully remove it?~~ **Decided: fully remove.** Authentik does not support magic links natively. Google OAuth + email/password covers the passwordless-ish UX that magic links currently provide.

## Validation

- [ ] Authentik deployed on K8s and accessible at `id.fluxvale.com`
- [ ] Users can sign up and log in via Authentik
- [ ] Phoenix OAuth2 authorize/callback endpoints work
- [ ] OIDC claims map correctly to User resource
- [ ] Dev-mode bypass works (no Authentik needed locally)
- [ ] Magic link auth fully removed
- [ ] React SPA auth flow works end-to-end
- [ ] Existing test suite passes with new auth
- [ ] CI passes (backend + frontend tests, coverage maintained)

## References

- Related epic: `fluxvale-wg2` (FlagSmith / trunk-based development — FlagSmith OIDC integration tracked there)
- Related epic: `fluxvale-5yx` (Monitoring / Grafana — Grafana OIDC integration tracked there)
- Current Phoenix auth: `apps/platform/lib/flux_vale/domains/accounts/`
- Current React auth: `apps/web/src/api/`, `apps/web/src/pages/Login.tsx`
- Authentik docs: https://docs.goauthentik.io/
- Authentik Helm chart: https://docs.goauthentik.io/install-config/install/kubernetes/
- Elixir OIDC libraries: `oidcc`, `assent`

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
