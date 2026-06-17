# beads Task: bz4.7 — Migrate existing pages & components to design tokens

## Goal

Replace all hardcoded Tailwind colors in existing pages and components with semantic design tokens, ensuring the entire app is brand-aligned and theme-ready.

## Context

Final task of the Design System epic (`fluxvale-bz4`). Once tokens (bz4.1), components (bz4.4–bz4.6), and the logo (bz4.2) are in place, this task sweeps through the codebase to replace hardcoded colors and adopt new components.

Depends on all previous tasks being complete.

## Decisions

### Migration Approach

- **Systematic color replacement** — search for hardcoded Tailwind color classes and replace with semantic tokens:
  - `bg-indigo-600` → `bg-primary`
  - `bg-indigo-700` → `bg-primary-hover`
  - `bg-indigo-100` → `bg-primary-muted`
  - `bg-gray-50` → `bg-surface-raised`
  - `bg-white` → `bg-surface`
  - `text-gray-900` → `text-content`
  - `text-gray-500` → `text-content-muted`
  - `text-gray-400` → `text-content-subtle`
  - `border-gray-200` → `border-border`
  - `border-gray-300` → `border-border-strong`
  - `bg-red-50` / `text-red-600` → `bg-danger/10` / `text-danger`
  - `ring-indigo-500` → `ring-primary`

- **Adopt new components** — replace ad-hoc `<button>` / `<input>` elements with `<Button>` / `<Input>` / `<Field>` where appropriate.
- **Replace Logo usages** — swap old `Logo` for new branded `Logo` component (already done in bz4.2, verify here).
- **Keep behavior unchanged** — this is a visual/structural migration, not a feature change.

### Files to Migrate (known)

| File | Changes |
|------|---------|
| `src/pages/login.tsx` | Hardcoded `bg-gray-50`, `bg-indigo-600`, `bg-red-50`, `text-red-600` |
| `src/pages/home.tsx` | Review for hardcoded colors |
| `src/pages/dashboard.tsx` | Review for hardcoded colors |
| `src/components/ui/Button.tsx` | Already refactored in bz4.4 — verify |
| `src/components/ui/Spinner.tsx` | Already refactored in bz4.6 — verify |
| `src/components/layout/AuthenticatedLayout.tsx` | Review for hardcoded colors; may be replaced by AppShell (bz4.5) |
| `src/features/auth/*` | Auth layout review |
| `src/features/dashboard/*` | Dashboard feature review |
| `src/features/pods/*` | Pods feature review |

### Discovery

A full grep for hardcoded color classes should be run at the start of this task to find all instances:
`rg "bg-(indigo|gray|red|green|blue|slate|zinc|neutral)-\d" src/`

## Scope Boundaries

**IN scope:** All pages and existing components in `apps/web/src/`.

**OUT of scope:** New features, behavior changes, backend changes.

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: all previous sub-tasks (bz4.1–bz4.6)
- All pages: `apps/web/src/pages/`
- All components: `apps/web/src/components/`

## Validation

- Zero hardcoded brand color classes remain (verify with ripgrep)
- All pages render correctly visually (manual review + screenshots if possible)
- Light theme looks brand-aligned
- `npm run ci` passes (lint, format, typecheck, test, build)

## Completion

- **Status:** Open
- **Claimed at:** —
