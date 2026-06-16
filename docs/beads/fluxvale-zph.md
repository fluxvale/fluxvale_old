# beads Task: fluxvale-zph — Redirect login to / instead of /dashboard

## Goal

Change the post-OIDC-login redirect from `/dashboard` to `/` so users land on the existing index page (which conditionally renders the dashboard for authenticated users).

## Context

PR #142 (fluxvale-eox) introduced a conditional home route — logged-out users see a landing page, authenticated users see the dashboard content, both at `/`. However, the `AuthPlug` still redirected to the non-existent `/dashboard` route after successful OIDC login. This caused a broken redirect until the frontend router fell back to `/`.

## Decisions

- Redirect to `web_url` (root) instead of `web_url <> "/dashboard"` — the index page already handles auth-state-based rendering.

## References

- PR #142 (fluxvale-eox): conditional home route
- `apps/platform/lib/flux_vale_web/plugs/auth_plug.ex:37` — the redirect

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-16
- **Closed at:** 2026-06-16
- **Merged via:** PR #151
