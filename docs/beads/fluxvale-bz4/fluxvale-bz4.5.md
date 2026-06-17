# beads Task: bz4.5 — Form & layout primitives

## Goal

Build form input primitives (beyond Input) and layout building blocks that pages compose from.

## Context

Fifth task of the Design System epic (`fluxvale-bz4`). Together with the core components (bz4.4), these complete the component vocabulary needed for feature pages.

Depends on `fluxvale-bz4.1` (tokens), `fluxvale-bz4.3` (Storybook), `fluxvale-bz4.4` (Field component used by form inputs).

## Decisions

All components follow the same conventions as bz4.4 (semantic tokens, `cn()`, forwardRef, typed, themed, Storybook stories).

### Form Components

| Component | Notes |
|-----------|-------|
| **Textarea** | Multi-line input, same focus/error/disabled patterns as Input. Resizable by default. |
| **Select** | Native `<select>` styled with tokens. Optional `error` state. Forwarded ref. |
| **Checkbox** | Custom-styled checkbox with token-based accent color (`accent-primary`). Label support. |
| **Switch** (if time permits) | Toggle switch built on checkbox. Defer to follow-up if scope is tight. |

### Layout Components

| Component | Notes |
|-----------|-------|
| **Container** | Max-width wrapper with responsive padding. Sizes: `sm`, `md`, `lg`, `xl`, `full`. |
| **Stack** | Flex column/row with consistent gap. Props: `direction`, `gap`, `align`, `justify`. Reduces verbose flex utility classes. |
| **PageHeader** | Title + optional subtitle + optional actions slot. Consistent page top section. |
| **AppShell** | The authenticated layout shell: sidebar (nav) + topbar (user menu, etc.) + main content area. Replaces/adapts the existing `AuthenticatedLayout.tsx`. |

### AppShell Notes

- The existing `AuthenticatedLayout.tsx` (`apps/web/src/components/layout/AuthenticatedLayout.tsx`) will be refactored into `AppShell` or replaced by it.
- Sidebar: collapsible nav with logo at top, nav items, theme toggle (future).
- Topbar: user avatar menu, optional breadcrumbs.
- Main: `<main>` with `Container` and `PageHeader`.
- Responsive: sidebar collapses to a drawer on mobile.

## Scope Boundaries

**IN scope:** The form + layout components listed above + Storybook stories.

**OUT of scope:** Feedback components (bz4.6), actual page migration (bz4.7). Switch may be deferred.

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: `fluxvale-bz4.1`, `fluxvale-bz4.3`, `fluxvale-bz4.4` (Field)
- Current layout: `apps/web/src/components/layout/AuthenticatedLayout.tsx`

## Validation

- All components render correctly in Storybook
- AppShell renders sidebar + topbar + main responsively
- Form components integrate with `Field` wrapper
- `npm run typecheck` passes
- `npm run ci` passes

## Completion

- **Status:** Open
- **Claimed at:** —
