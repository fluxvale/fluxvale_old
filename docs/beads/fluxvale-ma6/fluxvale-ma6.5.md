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

- **`DashboardHeader` is shared by every authenticated page** via `AuthenticatedLayout`
  (both loading + authed states), so changes here affect all authed surfaces — kept
  behavior-preserving.
- **Delete the local `StatCard` in `StatsGrid.tsx`**; adopt `ui/StatCard`. Map props:
  local `value`/`label`/`isLoading` → `value={isLoading ? "—" : value}` + `label`. The
  colored icon *tiles* (`bg-green-100`/`text-green-600`/…) are dropped (they violate the
  token rule); instead pass **semantic-colored lucide icons** as `ui/StatCard`'s `icon`
  prop — `CheckCircle2` (`text-success`), `Zap` (`text-primary`), `Clock`
  (`text-content-muted`) — so category hints survive without raw Tailwind colors.
- **GettingStartedCard → `<Card>` container only.** Its horizontal (icon-tile + content)
  layout doesn't fit `CardHeader`/`CardContent` vertical slots, so adopt `Card` as the
  outer box and keep the bespoke inner flex. Title stays `<h2>` (preserves `h1→h2`
  hierarchy; avoids the `.3`-style heading skip). CTAs → `<Button asChild><Link>`;
  icons `package`/`plus` → lucide `Package`/`Plus`. Loading skeleton (`.animate-pulse`)
  kept as-is (test-asserted; token-compliant).
- **DashboardHeader avatar → `ui/Avatar`** (size `md`); logout button → `<Button
  variant="ghost">` with lucide `LogOut`, keeping `title="Sign out"`. Null-user fallback
  (`?`) is preserved — `ui/Avatar` with no `name` renders `?`.
- **Avatar initials — ADOPT 2-char (approved).** Use `ui/Avatar` with `name={user.email}`;
  emails are single words → first 2 chars (`test@example.com` → "TE", `alice@fluxvale.com`
  → "AL"). Update the 2 pinning assertions: `dashboard.test.tsx` "T"→"TE",
  `DashboardHeader.test.tsx` "A"→"AL". Design-system-idiomatic per the task doc.
- **Dashboard page heading → `PageHeader`** (`title="Welcome back!"`, `description=…`).
- All deprecated `Icon` usages in the three feature components → `lucide-react`;
  eslint-disables removed. (`AuthenticatedLayout` keeps its own `Icon` for now — out of
  scope for .5; tracked for later cleanup.)

## Scope Boundaries

**IN scope:** `pages/dashboard.tsx`, `features/dashboard/{StatsGrid,GettingStartedCard,DashboardHeader}.tsx`, and tests.
**OUT of scope:** New KPI metrics; sidebar shell (that's `.9`, stretch).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, PageHeader), `.2` (token sweep)
- Local duplicate: `apps/web/src/features/dashboard/StatsGrid.tsx`

## Validation

- `dashboard.test.tsx` (6), `DashboardHeader.test.tsx` (2), `GettingStartedCard.test.tsx` (3) — all pass.
- Avatar assertions updated: `dashboard.test.tsx` "T"→"TE", `DashboardHeader.test.tsx` "A"→"AL" (reflects `ui/Avatar` 2-char email initials).
- Full web suite: 396/396 pass.
- typecheck, lint (0 errors), format:check, build all green.
- quality-gate verdict: READY TO COMMIT (no coverage regression).
- Dark-mode: tokens already semantic from `.2`; no raw color classes introduced.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #163
- **Branch:** `ma6.5-adopt-design-system-dashboard`
- **Automated review:** CODE_REVIEW_APPROVED (no issues — type safety, asChild correctness, a11y of icon-only logout button, token compliance, StatCard/Avatar prop mapping, and loading/null-user behavior all verified).
- **Outcome:** Dashboard + StatsGrid/GettingStartedCard/DashboardHeader migrated to the design-system library; local `StatCard` duplicate deleted; raw-color tiles replaced with semantic-colored lucide icons; avatar → `ui/Avatar` (2-char initials), logout → ghost `Button`. 396/396 tests + CI green.
