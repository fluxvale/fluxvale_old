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

- **`PodStatusBadge` → thin `ui/Badge` wrapper (NOT deleted).** The task doc said
  "delete + remove barrel export," but a grep shows `pages/pods/[id].tsx` (Pod detail,
  `.8`, **out of scope**) imports it from the `@/features/pods` barrel. Deleting it would
  break `.8`'s file. Instead, refactor `PodStatusBadge.tsx` to map `PodStatus → BadgeVariant`
  and render `<Badge dot>`, eliminating the raw-color duplicate while keeping the public
  API (`<PodStatusBadge status=... />`) and the barrel export stable. The barrel export is
  **kept** (deviation from the doc) so `.8` is unaffected.
- **Status → variant mapping preserves CURRENT semantics** (not the doc's alternative
  proposal), since recoloring statuses is a UX change beyond design-system adoption:
  `pending→neutral`, `deploying→primary`, `running→success`, `stopped→warning`,
  `error→danger`, unknown→`neutral`. Minor tradeoff: `deploying` loses its pulsing dot
  (`ui/Badge`'s dot isn't animatable) — acceptable; the "Deploying" label still conveys it.
- **PodCard container → `ui/Card`** (`p-5 hover:shadow-md transition-shadow`); internal
  layout (name Link, image/port, subdomain, resources, `PodActions`) preserved unchanged.
  `PodActions` already uses library components — left as-is.
- **Pod list page (`pages/pods/index.tsx`):**
  - Header → `<PageHeader title="Your Pods" description=… actions={<Button asChild>Create Pod</Button>}>`; conditional "Polling for status updates…" note rendered below.
  - Error box → `<Alert variant="danger" title="Failed to load pods">` + `<Button variant="danger">Retry</Button>`.
  - Empty state → `<EmptyState icon=… title="No pods yet" description=… action={<Button asChild>Deploy Your First App</Button>}>`.
- Tests preserved: labels ("Pending"/"Running"/…), custom className, status dot
  (`span.w-2.h-2`), and the page-level assertions ("Your Pods", "No pods yet",
  "Create Pod", "Failed to load pods", "Retry").

## Scope Boundaries

**IN scope:** `pages/pods/index.tsx`, `features/pods/components/{PodCard,PodStatusBadge}.tsx`, `features/pods/index.ts`, and tests.
**OUT of scope:** Create Pod form (`.7`); Pod detail (`.8`).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, EmptyState), `.2` (token sweep)
- Local duplicate: `apps/web/src/features/pods/components/PodStatusBadge.tsx`

## Validation

- `PodStatusBadge.test.tsx` (7), `PodCard.test.tsx` (7), `pages/pods/index.test.tsx` (6) — all pass (status labels, custom className, `span.w-2.h-2` dot, page assertions).
- Full web suite: 396/396 pass.
- typecheck, lint (0 errors), format:check, build all green.
- quality-gate verdict: READY TO COMMIT (no coverage regression).
- `pages/pods/[id].tsx` (.8) unaffected — barrel export + `<PodStatusBadge status=… />` API preserved.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #164
- **Branch:** `ma6.6-adopt-design-system-pod-list`
- **Automated review:** CODE_REVIEW_APPROVED (no issues — `PodStatus` index safety + unknown fallback, asChild correctness, a11y of Alert/EmptyState/Badge dots, token compliance, and all list-page state branches verified).
- **codecov/patch:** initially failed on 3 uncovered patch locations; fixed by removing unreachable `PodStatusBadge` fallbacks and adding Retry-click + transitional-pod test coverage. Final: all checks green incl. codecov/patch.
- **Outcome:** Pod list page + `PodCard`/`PodStatusBadge` migrated to the design-system library; `PodStatusBadge` → thin `ui/Badge` wrapper (kept for `.8`'s barrel dependency); raw-color status badges eliminated; 397/397 tests + CI green.
