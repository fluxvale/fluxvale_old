# beads Task: 0vj.4 — Add Dev-Mode Auth Bypass

## Goal

Local development works without Authentik running.

## Context

Developers need to run `apps/platform` and `apps/web` locally without deploying Authentik. This task adds a dev-only endpoint that sets a session cookie with a hardcoded test user, so the rest of the auth flow (session validation, API calls, protected routes) works identically to production.

This is a small, independent PR — no production code changes.

## Decisions

- **Dev-only endpoint**: `POST /api/auth/dev-login`, only wired when `Application.compile_env(:flux_vale, :dev_routes)` is true (dev and test environments).
- **Hardcoded test user**: uses Ash upsert on `unique_email` identity to create or find `dev@fluxvale.com` on each call.
- **Same session cookie**: uses the same HTTP-only cookie mechanism as production (`configure_session(renew: true)` + `put_session(:user_id, user.id)`). After calling this endpoint, all subsequent API calls work identically.
- **No pipeline**: the dev-login route uses `pipe_through([:fetch_session])` only — no auth plugs, since the user is unauthenticated at this point.
- **Frontend dev mode detection**: `VITE_AUTH_MODE=dev` env var controls whether the React app calls `/api/auth/dev-login` instead of redirecting to OIDC. Exported as `isDevAuth` from `auth-config.ts` for testability.
- **Frontend error handling**: if dev-login fails (backend not running), shows "Dev login failed. Is the backend running?" with a retry button.

## Steps

1. Add `POST /api/auth/dev-login` route (dev-only guard)
2. Create or look up hardcoded test user (upsert on unique_email)
3. Set session cookie with user ID (same as OAuth2 callback does)
4. Return user data in response
5. Add `devLogin` to frontend API client
6. Update login page to use dev-login when `VITE_AUTH_MODE=dev`
7. Add backend and frontend tests

## References

- Parent epic: `fluxvale-0vj`
- No dependencies — can be done in parallel with any other task
- Current session setup: `apps/platform/lib/flux_vale_web/endpoint.ex`
- Current auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Frontend auth config: `apps/web/src/api/auth-config.ts`

## Validation

- [x] `POST /api/auth/dev-login` sets session cookie in dev
- [x] Subsequent API calls (`GET /api/me`) return the test user
- [x] Endpoint returns 404 in non-dev environments (not compiled in)
- [x] No changes to production auth code
- [x] Backend tests: 314 pass (2 new dev-login tests)
- [x] Frontend tests: 200 pass (2 new dev mode tests)
- [x] All quality gates: compile, lint, dialyzer, typecheck, build pass

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-09
- **Closed at:** 2026-06-10
- **Merged via:** PR #129
- **Outcome:** Dev-login bypass is the default in development. Engineers run `make dev` and are automatically authenticated as dev@fluxvale.com without needing Authentik. Also disabled K8s client in dev config to remove local dev friction.
