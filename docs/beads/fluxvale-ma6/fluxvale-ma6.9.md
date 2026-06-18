# beads Task: ma6.9 — (Stretch) App-shell refactor

## Goal

Refactor the authenticated app shell from a top-bar-only layout to a `Sidebar`-based shell with a dark-mode toggle, aligned with `prototypes/dashboard.html`.

## Context

Stretch task of the Design System Adoption epic (`fluxvale-ma6`). The current `AuthenticatedLayout` is a `min-h-screen bg-gray-50` + top `DashboardHeader`. The design intent prototype envisions a sidebar nav + topbar shell, and the library now ships a `Sidebar` component. This is the largest single refactor and may be deferred post-launch.

Depends on `.5` (Dashboard) and `.6` (Pod list) — the shell wraps these pages.

## Decisions

- Replace `AuthenticatedLayout`'s shell with a `ui/Sidebar`-based app shell (sidebar nav grouped by section + topbar with user menu).
- Add a dark-mode toggle that flips `.dark` on `<html>` and persists to `localStorage`.
- Wrap the dashboard + pods pages inside the new shell.
- **May be deferred** — decide during `.1` planning whether this fits pre-launch scope.

## Scope Boundaries

**IN scope:** `components/layout/AuthenticatedLayout.tsx`, the new shell, dark-mode toggle + persistence.
**OUT of scope:** New nav destinations that don't already exist as routes; mobile-native drawer behavior beyond what `ui/Sidebar`'s collapsible rail provides.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.5` (Dashboard), `.6` (Pod list)
- Design intent: `apps/web/src/prototypes/dashboard.html`
- `Sidebar` component: `apps/web/src/components/ui/Sidebar.tsx`

## Validation

- Dashboard + pods pages render inside the new shell.
- Dark-mode toggle persists across reload.
- Sidebar collapses on narrow screens.
- `npm run ci` passes.

## Completion

- **Status:** Open (stretch)
- **Claimed at:** —
