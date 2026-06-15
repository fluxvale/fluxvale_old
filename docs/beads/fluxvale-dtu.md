# beads Task: dtu — Skip Authentik end-session on logout

## Goal

Simplify `useLogout` to redirect directly to `/` after dropping the Phoenix session, instead of routing through Authentik's end-session endpoint which always renders a confirmation page.

## Context

After PRs #143–#146 fixed the logout redirect chain, the end-session URL was correct and the race condition was resolved. However, Authentik's RP-initiated logout always renders a "Default Invalidation Flow" confirmation page with buttons ("Go back to overview", "Log out of authentik", "Log back into FluxVale Production") — even with a valid `post_logout_redirect_uri`. There is no built-in Authentik configuration to skip this page.

The engineer decided to accept the trade-off: skip the Authentik end-session entirely and redirect to `/` immediately. The Phoenix session is already dropped, so the user is logged out of FluxVale. The Authentik SSO session stays alive, which means the user can sign back in without re-entering credentials — standard SaaS behavior.

## Decisions

- **Remove the Authentik end-session call** from `useLogout`. Both dev-mode and production paths now just redirect to `/`.
- **Keep `authentikUrls.endSession`** in `auth-config.ts` and the blueprint configuration (PR #146) for reference/future use — they're just not called by the frontend logout flow anymore.
- **Remove the `authentikUrls` and `isDevAuth` imports** from `hooks.ts` — no longer needed after the simplification.

## References

- Logout hook: `apps/web/src/api/hooks.ts` (`useLogout`)
- Auth config: `apps/web/src/api/auth-config.ts` (kept but no longer used by logout)
- Previous fixes: PR #143 (logout to `/`), #144 (end-session URL), #145 (race condition), #146 (blueprint IaC)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR #147
- **Outcome:** Simplified `useLogout` to redirect directly to `/` after dropping the Phoenix session, skipping the Authentik end-session endpoint (which always renders a confirmation page). The Authentik SSO session stays alive — users can sign back in without re-entering credentials.
