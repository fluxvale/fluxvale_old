# beads Task: nna.5 — Add Dev-Mode Auth Bypass

## Goal

Local development works without Authentik running.

## Context

Developers need to run `apps/platform` and `apps/web` locally without deploying Authentik. This task adds a dev-only endpoint that sets a session cookie with a hardcoded test user, so the rest of the auth flow (session validation, API calls, protected routes) works identically to production.

This is a small, independent PR — no production code changes.

## Decisions

- **Dev-only endpoint**: `POST /api/auth/dev-login`, only wired when `Mix.env() == :dev`.
- **Hardcoded test user**: seeds or creates a known user (e.g., `dev@fluxvale.com`) on first call.
- **Same session cookie**: uses the same HTTP-only cookie mechanism as production. After calling this endpoint, all subsequent API calls work identically.
- **No frontend bypass**: the React app calls `/api/auth/dev-login` in dev instead of the OAuth2 authorize flow. Everything else (auth context, API client, protected routes) is unchanged.

## Steps

1. Add `POST /api/auth/dev-login` route (dev-only guard)
2. Create or look up hardcoded test user
3. Set session cookie with user ID (same as OAuth2 callback does)
4. Return user data in response
5. Add test for dev-login endpoint (dev-only)

## References

- Parent epic: `fluxvale-nna`
- No dependencies — can be done in parallel with any other task
- Current session setup: `apps/platform/lib/flux_vale_web/endpoint.ex`
- Current auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`

## Validation

- [ ] `POST /api/auth/dev-login` sets session cookie in dev
- [ ] Subsequent API calls (`GET /api/me`) return the test user
- [ ] Endpoint returns 404 in non-dev environments
- [ ] No changes to production auth code

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
