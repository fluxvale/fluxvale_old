# beads Task: bz4.1 — Design tokens & theming foundation

## Goal

Establish the design token system in Tailwind v4 using `@theme` CSS variables, install Inter, define brand + semantic color tokens (with light/dark pairs), and make all tokens available as Tailwind utilities.

## Context

First sub-task of the Design System epic (`fluxvale-bz4`). Everything else (logo, components, Storybook, migration) depends on these tokens existing. The web frontend currently has an empty `tailwind.config.js` and hardcoded colors scattered across components.

Brand identity (from ChatGPT-generated brand sheet, Jun 16 2026):
- **Indigo** `#6366F1`
- **Violet** `#8B5CF6`
- **Cyan** `#22D3EE`
- **Font**: Inter (Light 300, Regular 400, SemiBold 600, Bold 700)
- **Tagline**: "Effortless self-hosting for modern teams"

## Decisions

### Token Architecture

- **Tailwind v4 `@theme`** directive in `index.css` — the CSS-first config approach. The existing empty `tailwind.config.js` remains for potential plugin config but tokens live in CSS.
- **Two-tier token system**:
  1. **Brand tokens** — raw brand values (`--color-brand-indigo`, `--color-brand-violet`, `--color-brand-cyan`) — the source of truth, rarely change.
  2. **Semantic tokens** — role-based tokens that map to brand tokens (`--color-primary`, `--color-surface`, `--color-content`, `--color-border`, `--color-muted`, etc.) — what components reference. These differ between light and dark themes.
- **Light/dark pairs**: semantic tokens defined under `:root` (light defaults) and overridden under `.dark` (or `[data-theme="dark"]`). Light-first per engineer decision.
- **All tokens surface as Tailwind utilities** — e.g., `--color-primary` → `bg-primary`, `text-primary`, `border-primary`.

### Semantic Token Map (Light)

| Token | Light value | Purpose |
|-------|------------|---------|
| `--color-primary` | brand indigo `#6366F1` | Primary actions, links, focus rings |
| `--color-primary-hover` | indigo `#4F46E5` (indigo-700) | Hover state for primary |
| `--color-primary-active` | indigo `#4338CA` (indigo-800) | Active/pressed state |
| `--color-primary-muted` | indigo `#E0E7FF` (indigo-100) | Subtle backgrounds, badges |
| `--color-accent` | brand violet `#8B5CF6` | Secondary accent, gradients |
| `--color-accent-secondary` | brand cyan `#22D3EE` | Tertiary accent, gradient end |
| `--color-surface` | white `#FFFFFF` | Page/card backgrounds |
| `--color-surface-raised` | `#F9FAFB` (gray-50) | Subtle raised surfaces |
| `--color-surface-sunken` | `#F3F4F6` (gray-100) | Sunken/inset areas |
| `--color-content` | `#111827` (gray-900) | Primary text |
| `--color-content-muted` | `#6B7280` (gray-500) | Secondary text |
| `--color-content-subtle` | `#9CA3AF` (gray-400) | Tertiary text, placeholders |
| `--color-border` | `#E5E7EB` (gray-200) | Default borders, dividers |
| `--color-border-strong` | `#D1D5DB` (gray-300) | Emphasized borders |
| `--color-success` | `#10B981` (emerald-500) | Success states |
| `--color-warning` | `#F59E0B` (amber-500) | Warning states |
| `--color-danger` | `#EF4444` (red-500) | Error/destructive states |
| `--color-danger-hover` | `#DC2626` (red-600) | Danger hover |

### Semantic Token Map (Dark) — ready for future toggle

| Token | Dark value |
|-------|-----------|
| `--color-surface` | `#0F172A` (slate-900) |
| `--color-surface-raised` | `#1E293B` (slate-800) |
| `--color-surface-sunken` | `#020617` (slate-950) |
| `--color-content` | `#F1F5F9` (slate-100) |
| `--color-content-muted` | `#94A3B8` (slate-400) |
| `--color-content-subtle` | `#64748B` (slate-500) |
| `--color-border` | `#334155` (slate-700) |
| `--color-border-strong` | `#475569` (slate-600) |

### Typography

- Inter via `@fontsource/inter` (self-hosted, npm package — no Google Fonts, works offline).
- Font weights: 300 (Light), 400 (Regular), 600 (SemiBold), 700 (Bold).
- Type scale via Tailwind defaults (text-sm, text-base, text-lg, text-xl, text-2xl, etc.) — no custom scale needed for v1.
- Update `body` font-family in `index.css` to use Inter.

### Spacing / Radius

- Use Tailwind defaults (no custom spacing scale for v1).
- Radius: add `--radius-lg` (`0.5rem`) as the standard card/button radius if not already in Tailwind defaults.

### Gradient Utility

- Add a `bg-brand-gradient` utility for hero/marketing surfaces: `linear-gradient(135deg, var(--color-brand-indigo), var(--color-brand-violet), var(--color-brand-cyan))`.
- Primary buttons use solid `--color-primary`, NOT the gradient (per engineer decision).

## Scope Boundaries

**IN scope:**
- `@theme` block in `index.css` with all brand + semantic tokens
- Light/dark semantic token pairs
- Inter font installation + base typography
- Brand gradient utility
- Basic token reference story/page placeholder (Storybook story added in bz4.3)

**OUT of scope:**
- Component refactoring (bz4.4–bz4.6)
- Page migration (bz4.7)
- Logo component (bz4.2)
- Storybook setup (bz4.3) — but tokens should be structured so Storybook can consume them

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Current CSS: `apps/web/src/index.css`
- Current Tailwind config: `apps/web/tailwind.config.js`
- Tailwind v4 theme docs: https://tailwindcss.com/docs/theme
- @fontsource/inter: https://www.npmjs.com/package/@fontsource/inter
- Follows: this task
- Precedes: `fluxvale-bz4.2` (Logo), `fluxvale-bz4.3` (Storybook), `fluxvale-bz4.4`+ (components)

## Validation

- [x] `npm run build` succeeds with `@theme` tokens recognized by Tailwind (37.90 kB CSS, 7.30 kB gzipped)
- [x] `npm run typecheck` passes
- [x] Inter font loaded via `@fontsource/inter` (4 weights: 400, 500, 600, 700)
- [x] Token CSS variables present in built output (`--primary`, `--surface`, `--content`, `--color-brand-indigo`)
- [x] `bg-brand-gradient` custom utility defined
- [x] `npm run ci:check` passes (lint, format, typecheck, 213 tests pass)
- [ ] Manual browser verification of Inter rendering + dark mode toggle (deferred to bz4.3 Storybook)

## Completion

- **Status:** Complete
- **Claimed at:** 2026-06-17
- **Closed at:** 2026-06-17
- **Merged via:** PR #152
- **Outcome:** Design token foundation established — Inter font, brand tokens (indigo/violet/cyan), semantic tokens with light/dark pairs, `bg-brand-gradient` utility. Includes `on-primary` and `ring` tokens added during code review. AGENTS.md documented.
