# beads Task: 0vj.5 — Update React Login and Callback

## Goal

Replace the magic link login form with a "Sign in" button that initiates OIDC via Authentik.

## Context

The Phoenix OIDC endpoints are ready (`0vj.6`). The React frontend needs to use them instead of the magic link form. Authentik is being branded to look like part of FluxVale, so the button text is simply "Sign in" (not "Sign in with Authentik").

The backend handles the entire OIDC flow server-side:
- `GET /auth/user/authentik` → redirects browser to Authentik
- Authentik authenticates → redirects to `GET /auth/user/authentik/callback`
- On success: Phoenix sets session cookie, redirects to `{web_url}/dashboard`
- On failure: Phoenix redirects to `{web_url}/login?error=auth_failed`

No client-side `/auth/callback` route is needed — the backend redirects directly to `/dashboard` or `/login?error=...`.

## Decisions

- **Server-side redirect flow**: Login button does `window.location.href = "/auth/user/authentik"`. The entire OIDC dance is handled server-side. No client-side token handling.
- **No `/auth/callback` React route**: The backend redirects directly to `/dashboard` on success. No intermediate React callback page needed.
- **Error handling**: Login page reads `?error=` query param (set by backend on failure) and displays user-friendly messages.
- **Button text**: "Sign in" — Authentik is branded as part of FluxVale, so no third-party branding on the button.
- **Dev mode**: Deferred to `0vj.4`. For now, the login page always redirects to `/auth/user/authentik`.
- **Magic link removal**: Remove LoginForm, LoginSuccess, VerifyHandler, VerifyPage, and all magic link API methods/hooks.

## Steps

1. Update login page: replace magic link form with "Sign in" button that redirects to `/auth/user/authentik`
2. Add error handling for `?error=` query param on login page
3. Remove magic link components (LoginForm, LoginSuccess, VerifyHandler, VerifyPage)
4. Remove magic link API methods (`requestMagicLink`, `verifyMagicLink`) and hooks
5. Remove `/auth/verify` route from React router
6. Update barrel exports in `features/auth/index.ts`
7. Update tests

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.6` (Phoenix OAuth2 routes)
- Deferred: `fluxvale-0vj.4` (dev-mode bypass — not blocking)
- Backend auth plug: `apps/platform/lib/flux_vale_web/plugs/auth_plug.ex`
- Login page: `apps/web/src/pages/login.tsx`
- Auth feature: `apps/web/src/features/auth/`
- React router: `apps/web/src/App.tsx`

## Validation

- [x] Unauthenticated user hitting `/login` auto-redirects to `/auth/user/authentik` (OIDC flow)
- [x] After successful Authentik login, user lands on `/dashboard` with session cookie
- [x] Failed auth redirects to `/login?error=auth_failed` with error message displayed
- [x] Magic link form UI completely removed
- [x] `/auth/verify` route removed
- [x] No broken references to removed components
- [x] All 194 tests pass, new tests cover auto-redirect and error states

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-08
- **Closed at:** 2026-06-08
- **Merged via:** PR #127
- **Outcome:** Replaced magic link login with seamless OIDC auto-redirect to Authentik. Login page auto-redirects unauthenticated users to /auth/user/authentik; on failure shows error banner with retry link. Removed all magic link components, API methods, hooks, and tests.
