# beads Epic: bz4 — Design System Foundation

## Goal

Build a brand-aligned design system for FluxVale — design tokens, a core component library, and Storybook — so that UI feature development is fast, consistent, and themeable.

## Context

The web frontend (`apps/web`) currently has:
- An **empty** `tailwind.config.js` — no design tokens
- **Hardcoded colors** scattered across components (`bg-indigo-600`, `bg-gray-50`, etc.)
- A **placeholder logo** (lightning bolt icon, not the real brand mark)
- A **minimal** component set: `Button`, `Logo`, `Spinner`, `Icon`, `ConfirmDialog`
- `system-ui` font — not the **Inter** typeface specified in the brand sheet
- No dark mode support
- No component showcase or sandbox

A new logo / brand identity was generated (ChatGPT brand sheet, Jun 16 2026) defining:
- **Colors**: indigo `#6366F1` → violet `#8B5CF6` → cyan `#22D3EE`
- **Font**: Inter (Bold, SemiBold, Regular, Light)
- **Tagline**: "Effortless self-hosting for modern teams"
- **Icon**: stylized flowing "F" mark

This epic frontloads the design system so that feature work (dashboard, app management, settings, etc.) can move quickly with consistent, brand-aligned UI.

## Decisions

### Technology Choices

- **Tailwind v4 `@theme` CSS variables** for tokens (not `tailwind.config.js`). Tailwind v4's native CSS-first config is the right approach — keeps tokens in CSS, enables runtime theming, and is the documented v4 pattern. The existing empty `tailwind.config.js` can remain for plugin config if needed.
- **Storybook 8+** (`@storybook/react-vite`) for the component sandbox. Vite-native builder, industry standard, docs mode for living documentation. (Ladle was initially considered but its development has stalled.)
- **Inter font** via `@fontsource/inter` (self-hosted, no Google Fonts dependency) for both the app and Storybook.
- **Semantic token naming** (e.g., `--color-primary`, `--color-surface`, `--color-content`) mapped to brand palette. Components reference semantic tokens, never raw brand hex values.

### Theme Strategy

- **Light-first, dark-mode-ready.** Define token pairs (light/dark) from the start using CSS variables scoped under `:root` and `.dark`. The brand sheet leans dark, but the dashboard UX will be light-first with a future dark-mode toggle. All components must support both from day one.
- **CSS custom properties** as the single source of truth, consumed by Tailwind utilities (e.g., `bg-primary`, `text-content`).

### Component Scope (v1)

Core primitives needed for feature development:
- **Actions**: Button (refactor to gradient primary), IconButton
- **Forms**: Input, Textarea, Select, Checkbox, Field (label + error wrapper)
- **Containers**: Card, Badge, Avatar
- **Feedback**: Spinner (refactor), Alert, Skeleton, EmptyState
- **Layout**: Container, Stack, PageHeader, AppShell (sidebar + topbar)

Out of scope for v1 (follow-up): Table, Modal/Dialog (beyond existing ConfirmDialog), Tabs, Toast system, Tooltip, Dropdown menu.

### Brand Logo

- Build the Logo as an **inline SVG React component** (not an image asset) — scalable, themeable, no extra HTTP requests.
- Variants: full lockup (mark + wordmark), mark-only (favicon/app icon), and light/dark text variants.
- The actual SVG paths will be derived from the generated logo (Image 2 brand sheet / Image 3 lockup).

### Storybook

- Stories co-located with components (`Button.stories.tsx` next to `Button.tsx`)
- A top-level "Design Tokens" docs page that renders the full color palette, type scale, and spacing — serving as the brand reference
- Run on port 6006 (Storybook default) alongside the Vite dev server (3000)

## Resolved Decisions (engineer-approved 2026-06-16)

1. **Light-first** — dashboard defaults to light theme; dark token pairs defined and ready for a future toggle.
2. **Solid brand color for primary buttons** — gradient (indigo → violet → cyan) reserved for hero/marketing surfaces (login page, landing, etc.) only.
3. **Component scope approved** — v1 list as proposed; Table, Modal, Tabs, Toast, Tooltip, Dropdown deferred to follow-up.
4. **Storybook** (Ladle was initially chosen for its lighter footprint, but switched to Storybook after learning Ladle's development has stalled). Vite-native via `@storybook/react-vite`, `.stories.tsx` files co-located with components.

## Sub-task Breakdown

| Issue | Task | Phase | Status |
|-------|------|-------|--------|
| `fluxvale-bz4.1` | Design tokens & theming foundation (`@theme`, CSS variables, Inter font, brand + semantic colors, dark mode pairs) | 1 — Foundation | open |
| `fluxvale-bz4.2` | Brand Logo component & SVG assets (mark, wordmark, favicon) | 1 — Foundation | open |
| `fluxvale-bz4.3` | Storybook setup & configuration (Vite, fonts, tokens reference page) | 2 — Sandbox | open |
| `fluxvale-bz4.4` | Core UI components (Button refactor, Input, Card, Badge, Alert, Avatar, Field) | 3 — Components | open |
| `fluxvale-bz4.5` | Form & layout primitives (Textarea, Select, Checkbox, Container, Stack, PageHeader, AppShell) | 3 — Components | open |
| `fluxvale-bz4.6` | Feedback components (Spinner refactor, Skeleton, EmptyState) | 3 — Components | open |
| `fluxvale-bz4.7` | Migrate existing pages & components to design tokens | 4 — Migration | superseded by `fluxvale-ma6` |

## References

- Brand sheet image: `~/Downloads/ChatGPT Image Jun 16, 2026, 08_33_57 PM.png`
- Logo lockup image: `~/Downloads/ChatGPT Image Jun 16, 2026, 10_56_19 PM.png`
- Current Tailwind config: `apps/web/tailwind.config.js`
- Current CSS: `apps/web/src/index.css`
- Current components: `apps/web/src/components/ui/`
- Tailwind v4 theme docs: https://tailwindcss.com/docs/theme
- Storybook + Vite docs: https://storybook.js.org/docs/builders/vite

## Validation

_To be completed per sub-task. Overall validation:_
- All components have stories rendering in Storybook
- `npm run ci` passes (lint, format, typecheck, test, build)
- Existing pages render correctly after token migration
- Storybook builds without errors (`npm run build-storybook`)

## Completion

- **Status:** Planning
- **Started at:** 2026-06-16
