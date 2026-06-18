# beads Task: ma6.1 — Enabler: primitives + icon strategy

## Goal

Unblock the page migrations by delivering the three things the library is missing that the migrations depend on, and recording the icon-strategy decision.

## Context

First task of the Design System Adoption epic (`fluxvale-ma6`). Every per-page ticket (`.3`–`.8`) needs:
1. `Button` to render as a router `<Link>` (currently `Button` only renders `<button>`; many CTAs are `<Link>`/`<a>` styled as buttons).
2. A `PageHeader` primitive — every page repeats an `<h1 class="text-2xl/3xl font-bold text-gray-900">` + subtitle pattern.
3. A decided icon strategy — `Icon.tsx` (hand-rolled, 15 icons) coexists with `lucide-react` (already used by the new domain components). Pick one to avoid fragmentation.

## Decisions (resolved 2026-06-18, engineer-approved)

- **`Button asChild`**: Add `asChild?: boolean` via `@radix-ui/react-slot` (already a transitive dep at 1.3.0, added as direct). Standard shadcn/Radix `Slot` pattern — `<Button asChild><Link to="…"/></Button>` merges classes onto the child. When `asChild`, the `isLoading` swap is bypassed (Slot needs the single child element). No API break for existing `<Button>` usage.
- **`PageHeader`**: New `src/components/ui/PageHeader.tsx`. Props: `title` (string), `description?` (string), `actions?` (ReactNode, right-aligned, shrink-0), `breadcrumbs?` (ReactNode, rendered above title). Standalone (not Card-wrapped). Title renders as `<h1>` for page-level heading semantics.
- **Icon strategy — standardize on `lucide-react`**: `lucide-react` (^1.20.0) is the icon standard; the hand-rolled `Icon.tsx` (15 icons) is **deprecated** (frozen, no new usages). The 15 existing `<Icon>` usages across 9 files are migrated opportunistically during the per-page tickets (`.3`–`.8`) that already touch those files. `Icon.tsx` is deleted in `.10` once all consumers are migrated. Decision recorded via `bd remember` and a `@deprecated` JSDoc on the component.
- **`AppShell`**: deferred to `.9` (stretch) — not stubbed here.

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

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #158
- **Outcome:** Added `Button asChild` (via `@radix-ui/react-slot`) and the `PageHeader` primitive (`title`/`description`/`actions`/`breadcrumbs` slots). Recorded the icon-strategy decision: `lucide-react` is the standard, `Icon.tsx` deprecated (migrated during `ma6.3`–`ma6.8`, removed in `ma6.10`). Button.tsx + PageHeader.tsx at 100% coverage; web coverage 89.55% → 93.18%. Unblocks the per-page migration tickets.
