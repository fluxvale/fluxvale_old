# beads Task: nna.3 — Add OIDC Client Library and OAuth2 Routes to Phoenix

## Goal

Phoenix has the OIDC client library and new OAuth2 authorize/callback endpoints. Magic links still work — this is additive only.

## Context

Authentik is deployed and configured (`nna.1`, `nna.2`). Now Phoenix needs the ability to initiate and complete OIDC flows. This task adds the library and routes without removing anything — magic links continue to work so the app doesn't break during development.

The authorize endpoint redirects the browser to Authentik. The callback endpoint receives the authorization code, exchanges it for tokens, and stores them in the server-side session.

## Decisions

- **Library choice**: evaluate `oidcc` vs `assent`. Prefer whichever has better Ash/Phoenix integration and active maintenance.
- **Additive only**: no existing routes are removed. Magic link auth continues to work.
- **Session storage**: OIDC tokens stored in server-side session (same cookie mechanism as today).
- **Config**: Authentik client ID, secret, and discovery URL stored in runtime config (env vars).

## Steps

1. Add OIDC client library to Phoenix deps (`mix.exs`)
2. Add runtime config for Authentik (client ID, secret, discovery URL)
3. Add `GET /api/auth/authorize` — redirects to Authentik login
4. Add `GET /api/auth/callback` — exchanges code for tokens, stores in session
5. Add tests for authorize redirect and callback
6. Verify manually: hit `/api/auth/authorize`, login at Authentik, callback sets session cookie

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.2` (Authentik OIDC provider must be configured)
- Current auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Current router: `apps/platform/lib/flux_vale_web/router.ex`
- Elixir OIDC libraries: `oidcc`, `assent`

## Validation

- [ ] `GET /api/auth/authorize` redirects to Authentik login page
- [ ] After Authentik login, callback sets session cookie
- [ ] Magic link routes still work (no regressions)
- [ ] Config reads from environment variables
- [ ] Tests pass for new endpoints

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
