# beads Task: ma6.1 — Enabler: primitives + icon strategy

## Goal

Unblock the page migrations by delivering the three things the library is missing that the migrations depend on, and recording the icon-strategy decision.

## Context

First task of the Design System Adoption epic (`fluxvale-ma6`). Every per-page ticket (`.3`–`.8`) needs:
1. `Button` to render as a router `<Link>` (currently `Button` only renders `<button>`; many CTAs are `<Link>`/`<a>` styled as buttons).
2. A `PageHeader` primitive — every page repeats an `<h1 class="text-2xl/3xl font-bold text-gray-900">` + subtitle pattern.
3. A decided icon strategy — `Icon.tsx` (hand-rolled, 15 icons) coexists with `lucide-react` (already used by the new domain components). Pick one to avoid fragmentation.

## Decisions

- Add `asChild` slot support to `Button` (Radix `Slot` pattern) so `<Button asChild><Link to="..."/></Button>` works. Verify router `Link` merges `className` correctly via `cn()`.
- Add `PageHeader` component to `apps/web/src/components/ui/` — props: `title`, `description?`, `actions?`, `breadcrumbs?`. Co-located story + test.
- Icon strategy: recommend adopting `lucide-react` app-wide and migrating `Icon.tsx` usages (or formally scoping `Icon` to legacy). Record the decision in `docs/beads/fluxvale-ma6.md` and via `bd remember` if persistent.
- If `AppShell` is needed for `.9`, stub it here (optional — may defer to `.9`).

## Scope Boundaries

**IN scope:** `Button asChild`, `PageHeader` (+ story/test), icon-strategy decision recorded.
**OUT of scope:** Page migrations themselves (`.3`–`.8`); new component categories beyond the above.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Enabler for: `.3`, `.4`, `.5`, `.6`, `.7`, `.8`
- Existing `Button`: `apps/web/src/components/ui/Button.tsx`
- `cn()` utility: `apps/web/src/lib/utils.ts`

## Validation

- Storybook: `Button asChild` and `PageHeader` stories render.
- `npm run ci` passes (lint, format, typecheck, test, build).
- Decision recorded in `docs/beads/fluxvale-ma6.md` under Decisions.

## Completion

- **Status:** Open
- **Claimed at:** —
