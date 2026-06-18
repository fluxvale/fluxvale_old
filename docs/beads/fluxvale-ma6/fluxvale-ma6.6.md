# beads Task: ma6.6 — Pod list page + Pod components

## Goal

Migrate the Pod list page and the Pod feature components (`PodCard`, `PodStatusBadge`) to library components, removing the local `PodStatusBadge` duplicate.

## Context

Sixth task of the Design System Adoption epic (`fluxvale-ma6`). The pods list is the primary authenticated surface.
- `features/pods/components/PodStatusBadge.tsx` is a **local duplicate of `ui/Badge`** with raw `bg-green-50 text-green-700` / `bg-amber-50` / `bg-red-50`.
- `PodCard.tsx` hand-rolls the card container.
- `pages/pods/index.tsx` hand-rolls the empty state, error box, header, and "New Pod" CTA.
- `PodActions.tsx` already uses `ui/Button` + `ui/ConfirmDialog` — verify only.

Depends on `.1` (`Button asChild`, `EmptyState`) and `.2` (token sweep).

## Decisions

- **Delete `PodStatusBadge`**; replace with `ui/Badge` mapping: Running → `success` (dot), Pending/Starting → `warning`, Stopped → `neutral`, Error/Crashed → `danger`. Confirm the exact status enum from the API types.
- `PodCard` container → `ui/Card` + slots; keep `PodActions` as-is.
- Pod list page: empty-state card → `ui/EmptyState` (icon + title + description + action); error box → `ui/Alert variant="danger"`; "New Pod" CTA → `<Button asChild><Link to="/pods/new">`.
- Update `features/pods/index.ts` barrel: remove `PodStatusBadge` export.

## Scope Boundaries

**IN scope:** `pages/pods/index.tsx`, `features/pods/components/{PodCard,PodStatusBadge}.tsx`, `features/pods/index.ts`, and tests.
**OUT of scope:** Create Pod form (`.7`); Pod detail (`.8`).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, EmptyState), `.2` (token sweep)
- Local duplicate: `apps/web/src/features/pods/components/PodStatusBadge.tsx`

## Validation

- `pages/pods/index.test.tsx` passes.
- Status badges render correctly for each pod state; empty state renders when no pods.
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
