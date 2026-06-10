# fluxvale-hcq: Fix dev auth bypass leaking to staging/production

## Goal

Fix a security bug where the dev auth bypass endpoint was attempted in staging/production environments, breaking the login flow for real users.

## Context

PR #129 introduced a dev-login bypass for local development. The frontend `isDevAuth` flag used opt-out logic: `VITE_AUTH_MODE !== "oidc"`. In staging/production where `VITE_AUTH_MODE` is not set, `undefined !== "oidc"` evaluates to `true`, causing the login page to attempt `POST /api/auth/dev-login` instead of redirecting to Authentik OIDC.

While the backend correctly compile-guards the dev-login route (not compiled in `MIX_ENV=prod`), users in staging/production see the broken dev-login error UI instead of the Authentik redirect.

## Decisions

- **Inverted `isDevAuth` to opt-in**: Changed from `!== "oidc"` to `=== "dev"`. Only environments that explicitly set `VITE_AUTH_MODE=dev` get the dev-login bypass. Production/staging default to OIDC (secure by default).
- **Updated `.env.example`**: Now shows `VITE_AUTH_MODE=dev` as the opt-in setting for local development.
- **No backend changes needed**: The backend compile guard was already correct; the issue was purely frontend config logic.

## Reference

- `apps/web/src/api/auth-config.ts` — `isDevAuth` flag (line 5)
- `apps/web/.env.example` — documents `VITE_AUTH_MODE=dev`
- Related: `fluxvale-0vj.4` (original dev auth bypass implementation)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-10
- **Merged via:** PR #130
- **Outcome:** Inverted `isDevAuth` from opt-out to opt-in. Production/staging now default to OIDC auth.
