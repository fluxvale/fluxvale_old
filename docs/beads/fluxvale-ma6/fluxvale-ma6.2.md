# beads Task: ma6.2 — Design-token sweep

## Goal

Replace every raw Tailwind color utility class in the existing app with semantic design-token utilities, so the app is dark-mode-ready and brand-consistent. No markup changes — pure class rename.

## Context

Second enabler of the Design System Adoption epic (`fluxvale-ma6`). The tokens shipped under `fluxvale-bz4.1` define semantic utilities (`bg-surface`, `text-content`, `border-border`, `bg-danger`, `bg-success`, etc.), but existing pages still use raw `bg-white` / `text-gray-*` / `bg-red-50` / `bg-green-*` / `bg-amber-*` / `bg-blue-*` / `bg-purple-*` / `border-gray-*`. This violates the token guideline and breaks dark mode.

## Decisions

Canonical mapping (confirm against `apps/web/src/index.css` token list before applying):
- `bg-white` → `bg-surface` or `bg-surface-raised`
- `bg-gray-50`, `bg-gray-100` → `bg-surface-sunken`
- `bg-gray-200` → `bg-surface-raised` (or border token if used as divider)
- `text-gray-900` → `text-content`; `text-gray-700` → `text-content-muted`; `text-gray-500/600` → `text-content-muted`; `text-gray-400` → `text-content-subtle`
- `border-gray-200` → `border-border`; `border-gray-100` → `border-border`
- `bg-red-50`, `text-red-600/700/800`, `border-red-200` → `bg-danger-muted`, `text-danger`, `border-danger` (or just adopt `Alert` in the per-page tickets)
- `bg-green-50/100`, `text-green-600/700`, `bg-green-500/600` → `bg-success-muted`, `text-success`, `bg-success`
- `bg-amber-50/200`, `text-amber-700`, `bg-amber-500` → `bg-warning-muted`, `text-warning`, `bg-warning`
- `bg-blue-100`, `bg-purple-100` (StatsGrid icon tiles) → leave for `.5` (replaced by `ui/StatCard`)

No markup changes — pure class rename. Verify `.dark` theme works after sweep.

## Scope Boundaries

**IN scope:** Every file under `apps/web/src/{pages,features,components}` except `components/ui/` (already token-compliant).
**OUT of scope:** Markup/component changes (those happen in `.3`–`.8`); `components/ui/**`.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Enabler for: `.3`–`.8` (can run in parallel with first migrations)
- Tokens: `apps/web/src/index.css`, `apps/web/src/components/ui/tokens.stories.tsx`

## Validation

- `rg "bg-white|text-gray-|bg-red-|bg-green-|bg-amber-|bg-blue-|bg-purple-|border-gray-" apps/web/src/{pages,features,components}` returns 0 hits in the targeted trees (excluding documented exceptions).
- `npm run ci` passes.
- Manual dark-mode check: toggle `.dark` on `<html>`; every page renders legibly.

## Completion

- **Status:** Open
- **Claimed at:** —
