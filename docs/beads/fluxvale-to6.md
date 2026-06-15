# beads Task: to6 — Redirect logout to landing page

## Goal

Change the post-logout redirect from `/login` to `/` so that logging out lands the user on the public marketing landing page rather than immediately pushing them back into the sign-in flow.

## Context

After PR #142 added the GitHub-style conditional root route, logging out still redirected to `/login`. That meant a logged-out user could never see the new landing page via the logout flow — they were always funneled straight into the auth/OIDC redirect. Pointing logout at `/` lets the user see the marketing page (and explicitly choose "Sign in" when ready), which matches the intent of the conditional home route.

## Decisions

- Update all three redirect sites in `useLogout` (`apps/web/src/api/hooks.ts`): the dev-mode redirect, the Authentik `endSession` post-logout return URL, and the `catch` fallback.
- The Authentik return URL becomes the site root (`http://<origin>/`); Authentik will bounce back there after ending the SSO session, where `RootPage` renders the landing page for the now-unauthenticated visitor.
- Leave `auth-config.test.ts` untouched — its `/login` fixture tests the URL builder in isolation, not the logout flow.

## References

- Logout hook: `apps/web/src/api/hooks.ts` (`useLogout`)
- Conditional root route: `apps/web/src/pages/index.tsx` (PR #142)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR (to be filled on merge)
- **Outcome:** Logout now redirects to `/` (landing page) instead of `/login`, so logged-out users see the marketing page and can choose to sign in.
