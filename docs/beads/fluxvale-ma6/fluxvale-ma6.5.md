# beads Task: ma6.5 — Dashboard page

## Goal

Migrate the Dashboard page and its feature components (StatsGrid, GettingStartedCard, DashboardHeader) to library components, removing the local `StatCard` duplicate.

## Context

Fifth task of the Design System Adoption epic (`fluxvale-ma6`). The dashboard has the most visible duplication:
- `features/dashboard/StatsGrid.tsx` defines its **own local `StatCard`** with hardcoded `bg-green-100`/`bg-blue-100`/`bg-purple-100` icon tiles.
- `GettingStartedCard.tsx` hand-rolls a card + CTAs.
- `DashboardHeader.tsx` hand-rolls the user avatar (`w-9 h-9 bg-primary-muted rounded-full` + initial) and logout button.

Depends on `.1` (`Button asChild`, `PageHeader`) and `.2` (token sweep).

## Decisions

- **Delete the local `StatCard` in `StatsGrid.tsx`**; use `ui/StatCard`. Map props: local takes `iconBg`/`iconColor` strings + `value`/`label`; `ui/StatCard` takes `icon: ReactNode`, `label`, `value`, optional `delta`. Adapt the three KPI tiles.
- `GettingStartedCard` → `ui/Card` + slots; its CTAs → `<Button>` (with `asChild`+`<Link>`).
- `DashboardHeader` avatar → `ui/Avatar` (`name={user.email}`, size `md`); logout → `<Button variant="ghost">`.
- Dashboard page headings → `PageHeader` (from `.1`) where appropriate.

## Scope Boundaries

**IN scope:** `pages/dashboard.tsx`, `features/dashboard/{StatsGrid,GettingStartedCard,DashboardHeader}.tsx`, and tests.
**OUT of scope:** New KPI metrics; sidebar shell (that's `.9`, stretch).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, PageHeader), `.2` (token sweep)
- Local duplicate: `apps/web/src/features/dashboard/StatsGrid.tsx`

## Validation

- `pages/dashboard.test.tsx` passes.
- KPI tiles render via `ui/StatCard`; avatar shows initial correctly.
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
