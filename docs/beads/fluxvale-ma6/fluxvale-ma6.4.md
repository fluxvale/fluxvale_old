# beads Task: ma6.4 — Login + 404 pages

## Goal

Migrate the Login and 404 pages to library components.

## Context

Fourth task of the Design System Adoption epic (`fluxvale-ma6`). Both are small but high-visibility surfaces.
- `pages/login.tsx` hand-rolls an error box, the primary "Sign in with Authentik" button, and a dev-login link. `AuthLayout` uses a gray gradient background.
- `pages/404.tsx` hand-rolls a centered message and a raw `<Link>` button.

Depends on `.1` (`Button asChild`, `EmptyState`) and `.2` (token sweep).

## Decisions

- Login: error box → `<Alert variant="danger">`; primary OIDC button → `<Button>`; dev-login link → `<Button variant="secondary" asChild><Link>`; `AuthLayout` background → `bg-brand-gradient` (login is a reserved marketing surface).
- 404: message → evaluate `<EmptyState>`; raw link button → `<Button variant="secondary" asChild><Link>`.
- **Preserve OIDC redirect logic and dev-login (`POST /api/auth/dev-login`) behavior exactly.** No auth flow changes.

## Scope Boundaries

**IN scope:** `pages/login.tsx`, `pages/404.tsx`, `features/auth/components/AuthLayout.tsx`, and their tests.
**OUT of scope:** Authentik OIDC backend work (covered by `fluxvale-0vj` epic); dev-login gating changes.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, EmptyState), `.2` (token sweep)
- Auth context: `apps/web/src/features/auth/components/AuthLayout.tsx`

## Validation

- `pages/login.test.tsx` and `pages/404.test.tsx` pass.
- Manual: OIDC redirect fires correctly; dev-login (when `VITE_AUTH_MODE=dev`) creates session.
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
