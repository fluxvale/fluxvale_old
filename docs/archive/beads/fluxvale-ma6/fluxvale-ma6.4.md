# beads Task: ma6.4 — Login + 404 pages

## Goal

Migrate the Login and 404 pages to library components.

## Context

Fourth task of the Design System Adoption epic (`fluxvale-ma6`). Both are small but high-visibility surfaces.
- `pages/login.tsx` hand-rolls an error box, the primary "Sign in with Authentik" button, and a dev-login link. `AuthLayout` uses a gray gradient background.
- `pages/404.tsx` hand-rolls a centered message and a raw `<Link>` button.

Depends on `.1` (`Button asChild`, `EmptyState`) and `.2` (token sweep).

## Decisions

- **Login is an error-state page, not the OIDC-entry page the task doc assumed.** The OIDC
  redirect fires automatically in a `useEffect` (`window.location.href = "/auth/user/authentik"`).
  The rendered UI only appears when there's an error (`capturedError` or `devLoginError`),
  showing a "Try again" control. Both modes are preserved exactly:
  - OIDC "Try again" → `<Button asChild><a href="/auth/user/authentik">` (keeps `role="link"` + href; test: `getByRole("link", { name: /try again/i })`).
  - Dev "Try again" → `<Button type="button" onClick={...}>` (keeps `role="button"` + retry; test: `getByRole("button", { name: /try again/i })`).
- Login error box → `<Alert variant="danger">` with a lucide `AlertCircle` `icon`. Message
  becomes Alert body (`text-content`); minor visual shift (body no longer red) is the
  design-system idiom — strong color is reserved for the Alert title.
- Login icons `exclamation-circle`/`chevron-right` → lucide `AlertCircle`/`ChevronRight`;
  removes deprecated `Icon` import + eslint-disable.
- `AuthLayout` background `bg-gradient-to-br from-surface-raised to-surface-sunken` →
  `bg-brand-gradient`. Safe here (unlike `.3`): text lives inside a `bg-surface` white card,
  so the amber gradient is a page-level backdrop only — no amber-on-amber legibility issue.
- **404: keep the custom centered hero layout; do NOT use `EmptyState`.** `EmptyState` is a
  dashed-bordered list/table placeholder; the 404 is a full-page centered hero with a large
  "404" badge. Adopting `EmptyState` would lose the distinctive look and demote `<h1>`→`<h3>`.
  Migration is limited to: deprecated `Icon name="home"` → lucide `Home`, and the "Go Home"
  `<Link>` → `<Button asChild><Link>`.
- **Preserve OIDC redirect logic and dev-login (`POST /api/auth/dev-login`) behavior exactly.**
  No auth flow changes; the `useEffect` retry/redirect logic is untouched.

## Scope Boundaries

**IN scope:** `pages/login.tsx`, `pages/404.tsx`, `features/auth/components/AuthLayout.tsx`, and their tests.
**OUT of scope:** Authentik OIDC backend work (covered by `fluxvale-0vj` epic); dev-login gating changes.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, EmptyState), `.2` (token sweep)
- Auth context: `apps/web/src/features/auth/components/AuthLayout.tsx`

## Validation

- `pages/login.test.tsx` passes — 11/11 (OIDC + dev-mode suites). All auth behavior preserved exactly.
- `pages/404.tsx` has no test (unchanged from main); covered by typecheck + build.
- Full web suite: 396/396 pass.
- `npm run typecheck` — clean. `npm run lint` — 0 errors. `npm run format:check` — clean. `npm run build` — succeeds.
- Coverage: `login.tsx` unchanged from main (line 34 — the already-authenticated `navigate` — was uncovered before and after); quality-gate verdict READY TO COMMIT.
- Dark-mode: tokens already semantic from `.2`; no raw color classes introduced.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #162
- **Branch:** `ma6.4-adopt-design-system-login-404`
- **Automated review:** CODE_REVIEW_APPROVED (no issues — asChild correctness, test-pinned auth behavior, a11y, and token compliance all verified).
- **Outcome:** Login + 404 migrated to the design-system library (`Alert`, `Button asChild`, lucide-react icons); `AuthLayout` background moved to `bg-brand-gradient`. All OIDC/dev-login behavior preserved; 396/396 tests + CI green.
