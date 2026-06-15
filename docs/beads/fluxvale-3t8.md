# beads Task: 3t8 — Fix logout race condition

## Goal

Fix the race condition in `useLogout` that causes logout to silently re-authenticate the user instead of ending the session and showing the landing page.

## Context

After PRs #142 (conditional home route), #143 (redirect logout to `/`), and #144 (fix end-session URL), logout still didn't work. The user would click "Sign out", see `/login` briefly, and be logged back in immediately.

Production platform logs traced the exact sequence:

```
04:45:35.370  POST /api/auth/logout → 204   (session dropped ✓)
04:45:35.936  GET /auth/user/authentik → 302 (SPA redirects to LOGIN, not end-session!)
04:45:40.164  GET /api/me → 200              (user logged back in via SSO)
```

The browser never reached the Authentik end-session URL. Instead, it hit `/auth/user/authentik` (the OIDC **login** endpoint) 566ms after logout.

**Root cause:** `useLogout`'s `onSuccess` called `queryClient.removeQueries({ queryKey: queryKeys.auth.me })` before setting `window.location.href` to the end-session URL. The `removeQueries` triggered a refetch of `/api/me`, which returned 401 (session just dropped) → `null`. The mounted `useRequireAuth` hook (in `AuthenticatedLayout`) saw `user === null` and called `navigate("/login")`. The `LoginPage` rendered and set `window.location.href = "/auth/user/authentik"`, overriding the end-session URL. Since the Authentik SSO session was never ended, the user was silently re-authenticated.

## Decisions

- **Remove `removeQueries` entirely.** The full page navigation (`window.location.href`) destroys the SPA and clears all in-memory cache. The `removeQueries` was redundant and caused the race condition.
- **Remove the now-unused `useQueryClient()` call** from `useLogout`.
- **Added an inline comment** explaining why the cache must NOT be cleared, to prevent a future engineer from re-introducing the bug.

## References

- Logout hook: `apps/web/src/api/hooks.ts` (`useLogout`)
- Auth guard: `apps/web/src/features/auth/hooks.ts` (`useRequireAuth`)
- Login page: `apps/web/src/pages/login.tsx` (auto-redirects to `/auth/user/authentik`)
- Previous fixes: PR #142 (conditional home route), PR #143 (logout to `/`), PR #144 (end-session URL)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR (to be filled on merge)
- **Outcome:** Removed the `removeQueries` call that triggered the race condition. Logout now navigates directly to the Authentik end-session URL without being overridden by the login redirect.
