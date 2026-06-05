# beads Task: nna.8 — Update React Auth Context and API Client

## Goal

Auth hooks, context, and API client work with the new OIDC-backed session.

## Context

The login flow has changed (`nna.7`) but the auth context, hooks, and API client may still reference magic link patterns. This task updates the React auth layer to work cleanly with OIDC sessions and adds proper logout support.

The API client already uses `credentials: "include"` for cookies — this doesn't change. The main work is updating the auth context and hooks.

## Decisions

- **Same cookie pattern**: API client continues using `credentials: "include"`. No changes to how API calls are made.
- **Logout**: calls `POST /api/auth/logout` (Phoenix clears session), then redirects to Authentik logout URL to end the Authentik session too.
- **`useAuth` / `useMe`**: may need minor updates if the user response shape changes, but the mechanism (fetch `/api/me` with session cookie) stays the same.

## Steps

1. Update `useAuth` hook if needed (login method redirects to `/api/auth/authorize` instead of calling magic link endpoint)
2. Update auth context (login/logout methods)
3. Add logout: `POST /api/auth/logout` → redirect to Authentik end-session URL
4. Verify `useMe` / `useRequireAuth` still work (should be unchanged since `/api/me` reads session cookie)
5. Verify API client `credentials: "include"` works with new sessions
6. Verify protected routes and redirects still work

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.5` (login/callback flow must exist), `fluxvale-0vj.3` (Phoenix cutover)
- API client: `apps/web/src/api/client.ts`
- Auth hooks: `apps/web/src/features/auth/hooks.ts`
- Auth context: `apps/web/src/features/auth/` (if exists)

## Validation

- [ ] `useAuth` hook works with OIDC login flow
- [ ] Logout clears session and redirects to Authentik logout
- [ ] `useMe` returns authenticated user after OIDC login
- [ ] `useRequireAuth` redirects to login when unauthenticated
- [ ] All protected routes work correctly
- [ ] API calls include session cookie (`credentials: "include"`)

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
