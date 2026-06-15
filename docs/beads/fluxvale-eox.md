# beads Task: eox — GitHub-style conditional home route

## Goal

Make the `/` route render different pages based on authentication state — a public marketing landing page for logged-out visitors and the dashboard for authenticated users — mirroring GitHub's root-route behavior.

## Context

Commit `3b75577` ("Add Authentication to web") deleted the original `HomePage` and reassigned the `/` route directly to `DashboardPage`, which calls `useRequireAuth()`. As a side effect, every visitor to `/` was forced through the auth flow — there was no public landing page. We want logged-out visitors to see marketing content and a clear path to sign in, while logged-in users go straight to their dashboard.

## Decisions

- **Keep `DashboardPage` as-is.** It still uses `useRequireAuth` internally; that check is redundant but harmless when `RootPage` only renders it for authenticated users. Keeping it means `DashboardPage` stays safe to use on other routes without a parent guard.
- **`RootPage` is the single decision point** for the `/` route. It calls `useMe()` once and renders either `HomePage` or `DashboardPage`.
- **Loading state shows a spinner.** A brief spinner during the session check is predictable and avoids a flash of the wrong page. `useMe` has a 30s `staleTime`, so returning users resolve quickly.
- **Errors fall through to the landing page.** Mirrors `useRequireAuth`'s stance of not treating transient network failures as logged-out — the user can retry sign-in from the landing page.
- **Marketing page is intentionally minimal.** Header with logo + sign-in link, hero with CTAs, three-feature grid, footer. Styled with existing Tailwind tokens (indigo-600, gray-50) and reuses `Logo` / `Icon` components.

## References

- Regression introduced in: commit `3b75577` (PR #11)
- Route config: `apps/web/src/App.tsx`
- Smart root: `apps/web/src/pages/index.tsx`
- Marketing page: `apps/web/src/pages/home.tsx`
- Auth hook: `apps/web/src/features/auth/hooks.ts` (`useRequireAuth`)
- Session hook: `apps/web/src/api/hooks.ts` (`useMe`)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR #142
- **Outcome:** Added `RootPage` smart component that renders `DashboardPage` for authenticated users and a new public `HomePage` marketing landing page for logged-out visitors. Fixed the regression where `/` forced every visitor through the auth flow. Includes 100%-coverage tests for both new components.
