# beads Task: 0vj.7 — Update React Auth Context and API Client

## Goal

Ensure the React auth layer works cleanly with OIDC sessions, including redirecting to Authentik's end-session URL on logout.

## Context

The OIDC cutover (`0vj.3`) and login page update (`0vj.5`) are complete. The login flow now redirects to `/auth/user/authentik` and the callback is handled by Phoenix.

After thorough exploration, most of the auth layer already works correctly with OIDC:
- `useMe()` — works with session cookie, returns `null` on 401
- `useRequireAuth()` — redirects to `/login` when unauthenticated, error-resilient
- `api.auth.me()` — `GET /api/me` with `credentials: "include"`
- `api.auth.logout()` — `POST /api/auth/logout`, returns 204
- `useLogout()` — calls API, clears query cache
- Login page — auto-redirects to `/auth/user/authentik`
- Protected routes — all use `useRequireAuth()` + `AuthenticatedLayout`

The one remaining gap: **logout doesn't end the Authentik SSO session**. After `POST /api/auth/logout` drops the Phoenix session, the user's SSO session at Authentik remains active. Clicking "Sign in" again would silently log them back in without re-prompting for credentials.

## Decisions

- **Same cookie pattern**: API client continues using `credentials: "include"`. No changes to how API calls are made.
- **Same query architecture**: No AuthContext/Provider — auth state stays in TanStack Query cache (`["auth", "me"]`). This is clean and works well.
- **Logout flow**: After successful `POST /api/auth/logout` (Phoenix drops session), the frontend redirects to Authentik's end-session URL (`/application/o/end-session/`) to terminate the SSO session. After Authentik logs out, the user is redirected back to the app's login page.
  - The Authentik end-session URL is `{AUTHENTIK_BASE_URL}/application/o/end-session/` with an optional `post_logout_redirect_uri` parameter pointing to the app's login page.
  - The backend already has `AUTHENTIK_BASE_URL` in its config (defaults to `http://localhost:9000`). The frontend needs to know this URL too.
  - **Approach**: The frontend will construct the Authentik end-session URL using the same base URL. We'll add a `VITE_AUTHENTIK_BASE_URL` env var (defaulting to `http://localhost:9000` for dev) and use it to construct the logout redirect.
- **`useLogout` hook update**: After successful API logout, instead of just clearing cache and navigating to `/login`, the hook should redirect to the Authentik end-session URL with a `post_logout_redirect_uri` back to the app's login page.
- **No backend changes needed**: The backend's `POST /api/auth/logout` already correctly drops the Phoenix session. The Authentik SSO session termination is a client-side redirect.

## Steps

1. Add `VITE_AUTHENTIK_BASE_URL` env var to `.env.example` and vite config
2. Update `useLogout` hook to redirect to Authentik end-session URL after successful API logout
3. Update `AuthenticatedLayout` to use the new logout behavior
4. Verify all auth flows work: login, logout, session expiry, protected routes
5. Update tests

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.5` (login/callback), `fluxvale-0vj.3` (Phoenix cutover)
- API client: `apps/web/src/api/client.ts`
- Auth hooks: `apps/web/src/features/auth/hooks.ts`
- API hooks: `apps/web/src/api/hooks.ts`
- Authenticated layout: `apps/web/src/components/layout/AuthenticatedLayout.tsx`
- Authentik end-session docs: https://goauthentik.io/docs/providers/oauth2

## Validation

- [ ] Logout clears Phoenix session AND redirects to Authentik end-session URL
- [ ] After logout, user is redirected back to the app's login page
- [ ] After full logout, clicking "Sign in" prompts for Authentik credentials (SSO session is terminated)
- [ ] `useMe` still returns authenticated user after OIDC login
- [ ] `useRequireAuth` still redirects to login when unauthenticated
- [ ] All protected routes still work
- [ ] API calls include session cookie (`credentials: "include"`)
- [ ] All existing tests pass, new logout behavior is tested

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-08
- **Closed at:** 2026-06-08
- **Merged via:** PR #128
- **Outcome:** Added Authentik end-session redirect on logout so both the Phoenix session and the Authentik SSO session are terminated. Most of the auth layer already worked with OIDC — only the logout redirect was missing.
