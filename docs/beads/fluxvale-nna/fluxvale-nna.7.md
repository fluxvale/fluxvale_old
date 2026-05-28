# beads Task: nna.7 — Update React Login and Callback

## Goal

Login page redirects to Authentik; callback page handles the OAuth2 redirect.

## Context

The Phoenix OAuth2 endpoints are ready (`nna.3`). The React frontend needs to use them instead of the magic link form. The login page redirects to `/api/auth/authorize`, Authentik handles authentication, and redirects back to a new callback page at `/auth/callback`.

## Decisions

- **Server-side redirect flow**: login page redirects browser to Phoenix `/api/auth/authorize` → Authentik → Phoenix `/api/auth/callback` → redirect to React `/auth/callback`. The session cookie is set by Phoenix during the callback.
- **Callback page**: new React route at `/auth/callback` that handles the post-Authentik redirect. Shows a loading state, then redirects to dashboard.
- **Error handling**: display user-friendly messages for denied access, expired sessions, etc.
- **Dev mode**: login page calls `POST /api/auth/dev-login` instead (see `nna.5`).

## Steps

1. Add `/auth/callback` route to React router
2. Create callback page component (loading state → redirect to dashboard)
3. Update login page: replace magic link form with "Sign in" button
4. "Sign in" redirects to `/api/auth/authorize` (or `/api/auth/dev-login` in dev)
5. Handle error states in callback (query params or error page)
6. Remove magic link form UI components

## References

- Parent epic: `fluxvale-nna`
- Depends on: `fluxvale-nna.3` (Phoenix OAuth2 routes), `fluxvale-nna.5` (dev-mode bypass)
- Current login page: `apps/web/src/pages/Login.tsx` or `apps/web/src/features/auth/`
- React router: `apps/web/src/App.tsx` or equivalent
- Vite proxy config: `apps/web/vite.config.ts`

## Validation

- [ ] Clicking "Sign in" redirects to Authentik login page
- [ ] After Authentik login, redirects back to `/auth/callback`
- [ ] Callback page shows loading state then redirects to dashboard
- [ ] Auth errors display user-friendly messages
- [ ] Dev mode calls `/api/auth/dev-login` instead
- [ ] Magic link form UI removed
- [ ] No broken references to removed components

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
