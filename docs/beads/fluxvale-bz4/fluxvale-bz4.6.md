# beads Task: bz4.6 — Feedback components

## Goal

Build the feedback/status components used to communicate loading, empty, and background states to users.

## Context

Sixth task of the Design System epic (`fluxvale-bz4`). These components are used across data-heavy pages (lists, tables, async content).

Depends on `fluxvale-bz4.1` (tokens) and `fluxvale-bz4.3` (Storybook).

## Decisions

All components follow the same conventions (semantic tokens, `cn()`, typed, themed, Storybook stories).

### Component List

| Component | Notes |
|-----------|-------|
| **Spinner** (refactor) | Existing component refactored to use `border-primary` / `border-primary-muted` tokens instead of hardcoded `indigo`. Add `label` for a11y (already exists). Keep sizes sm/md/lg. |
| **Skeleton** | Shimmer placeholder block for loading content. Props: `className` for sizing. Animated `animate-pulse` with `bg-surface-sunken`. |
| **EmptyState** | Centered illustration/icon + title + description + optional action (CTA button). Used for empty lists, no results, onboarding prompts. |

### Spinner Refactor Notes

- Replace `border-indigo-100` → `border-primary-muted`
- Replace `border-indigo-600` → `border-primary`
- No API changes — backward compatible

## Scope Boundaries

**IN scope:** The 3 components listed above + Storybook stories.

**OUT of scope:** Toast/notification system (deferred), progress bars (deferred), page migration (bz4.7).

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: `fluxvale-bz4.1`, `fluxvale-bz4.3`
- Current Spinner: `apps/web/src/components/ui/Spinner.tsx`

## Validation

- Spinner uses token colors (verify no hardcoded indigo)
- Skeleton animates smoothly
- EmptyState renders icon, title, description, and action correctly
- All components render in Storybook
- `npm run ci` passes

## Completion

- **Status:** Open
- **Claimed at:** —
