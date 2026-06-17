# beads Task: bz4.4 — Core UI components

## Goal

Build the core set of reusable UI primitives that feature development depends on, using the design tokens from bz4.1.

## Context

Fourth task of the Design System epic (`fluxvale-bz4`). These are the highest-traffic components used across dashboard, forms, and app management UI.

Depends on `fluxvale-bz4.1` (tokens) and `fluxvale-bz4.3` (Storybook for stories).

## Decisions

All components:
- Use semantic tokens (`bg-primary`, `text-content`, `border-border`) — never raw hex
- Support `className` prop via `cn()` utility for overrides
- Forward refs where appropriate
- Are fully typed with TypeScript
- Support light/dark themes automatically via tokens
- Have co-located `.stories.tsx` files for Storybook

### Component List

| Component | Notes |
|-----------|-------|
| **Button** (refactor) | Existing component refactored to use tokens. Variants: primary (solid `bg-primary`), secondary, danger, ghost, outline. Sizes: sm, md, lg. Supports `isLoading`. |
| **IconButton** | Square icon-only button with `aria-label` required. Same variants as Button. |
| **Input** | Text input with token-based focus ring (`focus:ring-primary`), error state (red border), disabled state. Forwarded ref. |
| **Field** | Wrapper: label + helper text + error message + children (input/select/etc.). The layout primitive for forms. |
| **Card** | Surface container: `bg-surface`, `border-border`, rounded, optional header/footer slots via sub-components. |
| **Badge** | Small status pill. Variants: default, primary, success, warning, danger. |
| **Alert** | Inline message block. Variants: info, success, warning, danger. Optional icon + title. |
| **Avatar** | Circular image or initials fallback. Sizes: sm, md, lg. |

### Button Refactor Notes

- Replace hardcoded `bg-indigo-600` with `bg-primary` (semantic token)
- Replace hardcoded `bg-red-600` (danger) with `bg-danger`
- Focus ring uses `focus:ring-primary`
- No gradient on primary (per engineer decision — gradients reserved for heroes)
- Keep existing API (`variant`, `size`, `isLoading`, `loadingText`) for backward compat

## Scope Boundaries

**IN scope:** The 8 components listed above + their Storybook stories.

**OUT of scope:** Layout primitives (bz4.5), feedback components (bz4.6), page migration (bz4.7).

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: `fluxvale-bz4.1` (tokens), `fluxvale-bz4.3` (Storybook)
- Current Button: `apps/web/src/components/ui/Button.tsx`
- `cn()` utility: `apps/web/src/lib/utils.ts`

## Validation

- All components render correctly in Storybook (all variants/sizes/states)
- Light and dark themes both look correct
- `npm run typecheck` passes
- Component tests pass (basic render + prop tests)
- `npm run ci` passes

## Completion

- **Status:** Open
- **Claimed at:** —
