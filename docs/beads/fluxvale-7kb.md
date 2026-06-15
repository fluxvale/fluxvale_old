# beads Task: fluxvale-7kb — RP-initiated logout with id_token_hint

## Goal

Implement standard OIDC RP-initiated logout: capture the ID token during the OIDC callback, store it in the Phoenix session, and at logout time redirect to Authentik's end-session endpoint with `id_token_hint` so Authentik ends the SSO session and redirects to the landing page without a confirmation page.

## Context

Previous logout fixes (PRs #143–#147) tried various approaches but never solved the core problem: ending the Authentik SSO session cleanly. PR #147 skipped the end-session endpoint entirely (SSO session stays alive). The root cause of the confirmation page was a missing `id_token_hint` parameter — without it, Authentik can't identify which session to end and asks for confirmation.

Key infrastructure findings:
- OIDC end-session endpoint: `https://id.fluxvale.com/application/o/fluxvale-production/end-session/`
- Backend `AUTHENTIK_BASE_URL` is already the full app-specific path in K8s
- Blueprint (PR #146) registers `https://www.fluxvale.com/` and `https://staging.fluxvale.com/` as `post_logout_redirect_uri` entries
- The `fluxvale-logout` invalidation flow (non-interactive `UserLogoutStage`) is already configured on both providers

## Decisions

- **Store ID token in session** (not DB) — ID tokens are short-lived (~5min), ephemeral, and only needed for the RP-initiated logout. Session storage (encrypted cookie) is sufficient and avoids schema changes.
- **Process dictionary to pass ID token** from `SetUserFromOidc.change/3` to `AuthPlug.handle_success/4` — both run in the same request process. The OIDC tokens (`oauth_tokens` argument) are available in the changeset but not in `handle_success`. Process dict is request-scoped, cleaned up immediately.
- **Always return JSON 200 from logout** — even in dev mode (no ID token). Returns `{}` or `{ end_session_url: "..." }`. This avoids needing two different response handling paths on the frontend.
- **Backend builds the end-session URL** — the backend knows `AUTHENTIK_BASE_URL`, the ID token, and the `web_url`. Frontend just navigates to whatever URL the backend returns.
- **`post_logout_redirect_uri` uses trailing slash** — blueprint registers `https://www.fluxvale.com/` (strict match), so the URL must include the trailing slash.

## References

- OIDC RP-initiated logout spec: https://openid.net/specs/openid-connect-rpinitiated-1_0.html
- Authentik end-session endpoint confirmed via `.well-known/openid-configuration`
- Previous fixes: PR #143 (logout to `/`), #144 (end-session URL), #145 (race condition), #146 (blueprint IaC), #147 (skip end-session)

## Validation

- Backend: `mix test` — updated auth_controller_test and auth_plug_test
- Frontend: `npm run test:run` — updated hooks.test.ts
- Manual: Sign in via Authentik → click Sign out → should end at landing page `/` with no confirmation page → clicking "Sign in" should require re-authentication (SSO session ended)
- CI: All checks pass on PR

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-15
- **Closed at:** 2026-06-15
- **Merged via:** PR #148
- **Outcome:** OIDC RP-initiated logout implemented. ID token captured via `after_action` in `SetUserFromOidc`, passed through Process dictionary to `AuthPlug.handle_success`, stored in encrypted session. At logout, backend constructs end-session URL with `id_token_hint` + `post_logout_redirect_uri`. Authentik ends the SSO session and redirects to the landing page without a confirmation page. Automated code review found and fixed: stale token leak on `handle_failure` (keepalive), pre-commit side effect risk (`after_action`), and missing documentation.
