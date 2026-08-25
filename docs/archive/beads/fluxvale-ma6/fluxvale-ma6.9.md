# beads Task: ma6.9 — (Stretch) App-shell refactor

## Goal

Refactor the authenticated app shell from a top-bar-only layout to a `Sidebar`-based shell with a dark-mode toggle, aligned with `prototypes/dashboard.html`.

## Context

Stretch task of the Design System Adoption epic (`fluxvale-ma6`). The current `AuthenticatedLayout` is a `min-h-screen bg-gray-50` + top `DashboardHeader`. The design intent prototype envisions a sidebar nav + topbar shell, and the library now ships a `Sidebar` component. This is the largest single refactor and may be deferred post-launch.

Depends on `.5` (Dashboard) and `.6` (Pod list) — the shell wraps these pages.

## Decisions

- **Shell architecture:** `AuthenticatedLayout`'s logged-in branch renders a new
  `AppShell` = flex row with `ui/Sidebar` (brand header + nav + footer) + a main
  content column. The auth-error and logout-error paths are preserved verbatim
  (they're pinned by `AuthenticatedLayout.test.tsx`).
- **`DashboardHeader` retired; its user-menu absorbed into the sidebar footer.**
  The brand (Logo) moves to the sidebar header; the user avatar/email/"Free Plan"/
  "Sign out" move to the sidebar footer. All text the tests pin is preserved:
  `dashboard.test.tsx` ("FluxVale", "test@example.com" ×2, "TE" avatar, "Free Plan",
  "Sign out") and `AuthenticatedLayout.test.tsx` ("Sign out" → logout-error banner).
- **Nav scope = real routes only** (see open question). The only authed routes are
  `/` (Dashboard) and `/pods` (Pods); the prototype's other sections (App catalog,
  Instances, Backups, Domains, Billing, Settings) have no routes, and the task
  excludes "new nav destinations." Active state derived from `useLocation`.
- **Dark-mode toggle:** new `useTheme` hook flips `.dark` on `<html>` (the mechanism
  `index.css` already supports via `@custom-variant dark`), persisted to
  `localStorage["fluxvale-theme"]`. A tiny inline script in `index.html` applies the
  saved theme **before first paint** (no FOUC). Default on first visit = see question.
- **Mobile:** `ui/Sidebar`'s `collapsed` rail on narrow screens (in scope); no
  native drawer (out of scope). A menu button toggles collapse.
- **Coverage:** rewrite is large → many lines become patch lines. Run the local
  patch-coverage check before pushing; add tests for the new shell + theme hook so
  `codecov/patch` is green first try (the `.6`/`.7`/`.8` lesson).

## Scope Boundaries

**IN scope:** `components/layout/AuthenticatedLayout.tsx`, the new shell, dark-mode toggle + persistence.
**OUT of scope:** New nav destinations that don't already exist as routes; mobile-native drawer behavior beyond what `ui/Sidebar`'s collapsible rail provides.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.5` (Dashboard), `.6` (Pod list)
- Design intent: `apps/web/src/prototypes/dashboard.html`
- `Sidebar` component: `apps/web/src/components/ui/Sidebar.tsx`

## Validation

- `useTheme.test.ts` (6), `AppShell.test.tsx` (8), `AuthenticatedLayout.test.tsx` (7) — all pass; full web suite **419/419, 0 unhandled errors**.
- Dashboard + Pods pages render inside the new shell; existing page tests preserved (shell elements — Logo, email, "TE" avatar, "Free Plan", "Sign out" — surface in the sidebar footer/header).
- typecheck, lint (0 errors), format:check, build all green; quality-gate verdict READY TO COMMIT.
- **codecov/patch verified clean locally before push** — `useTheme.ts`, `AppShell.tsx`, `AuthenticatedLayout.tsx` have zero uncovered patch lines (only the `useTheme` SSR `typeof window` guard is `istanbul ignore next`-annotated as untestable in jsdom).
- Dark-mode: `.dark` toggled on `<html>`, persisted to `localStorage["fluxvale-theme"]`, applied pre-paint by an inline `index.html` script (no FOUC), defaults to OS `prefers-color-scheme`.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-19
- **Closed at:** 2026-06-19
- **Merged via:** PR #167
- **Branch:** `ma6.9-app-shell-sidebar-darkmode`
- **Automated review:** 2 LOW findings — fixed the no-FOUC `index.html` script to validate the stored theme identically to `useTheme` (was: accepted any truthy value → potential flash on a corrupt value); kept `item.href!` (controlled static nav config; the suggested stricter type doesn't propagate into the Sidebar's `renderItem` callback param). CI + codecov/patch re-green.
- **CI note:** first run failed in CI (real `localStorage` leaked theme state across `useTheme` tests — locally jsdom omits localStorage); fixed with per-test in-memory localStorage isolation.
- **Outcome:** Authenticated app shell refactored to a `ui/Sidebar` layout with dark-mode toggle (`.dark` on `<html>`, localStorage persistence, OS-preference default, no-FOUC inline script). `DashboardHeader` retired. 419/419 tests + CI (incl. codecov/patch) green.
