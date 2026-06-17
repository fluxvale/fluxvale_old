# beads Task: bz4.3 — Storybook setup & configuration

## Goal

Install and configure Storybook 8+ (`@storybook/react-vite`) as the component sandbox for the FluxVale design system, with a Design Tokens reference page that renders the full color palette, type scale, and spacing.

## Context

Third task of the Design System epic (`fluxvale-bz4`). Storybook is the industry-standard component sandbox, providing the component showcase the engineer wants for previewing UI components during development, plus docs mode for living documentation.

> **Note:** Ladle was initially considered for its lighter footprint, but its development has stalled. Storybook is actively maintained and is the safer long-term choice.

Depends on `fluxvale-bz4.1` (tokens must exist) and ideally `fluxvale-bz4.2` (logo to showcase).

## Decisions

- **Storybook 8+** with `@storybook/react-vite` framework — Vite-native builder, no Webpack, fast startup.
- **Port**: 6006 (Storybook default), runs alongside Vite dev server (3000).
- **Config**:
  - `.storybook/main.ts` — framework (`@storybook/react-vite`), story glob pattern (`../src/**/*.stories.tsx`), addons (`@storybook/addon-essentials`, `@storybook/addon-themes` for light/dark toggle).
  - `.storybook/preview.ts` — import `../src/index.css` so Tailwind + tokens apply to all stories. Configure `initialViewport` and theme toggle.
- **Story conventions**: CSF 3 (Component Story Format). Each component exports a `Default` story plus named variants (e.g., `Primary`, `Secondary`, `Danger` for Button).
- **Design Tokens reference story**: a dedicated story at `src/components/ui/tokens.stories.tsx` that renders:
  - Full color palette (brand + semantic, light + dark)
  - Type scale (Inter weights and sizes)
  - Spacing/radius scale
  - Gradient swatch
- **npm scripts**: `storybook` (dev server) and `build-storybook` (static build).

## Scope Boundaries

**IN scope:**
- Storybook installation and `.storybook/` config
- `.storybook/main.ts` with Vite framework + addons
- `.storybook/preview.ts` with Tailwind CSS import + theme config
- npm scripts (`storybook`, `build-storybook`)
- Design Tokens reference story
- Story stubs for existing components (Button, Spinner) — real stories filled in bz4.4+

**OUT of scope:**
- Writing stories for new components (done per-component in bz4.4–bz4.6)
- CI integration for Storybook builds (follow-up)
- Deploying Storybook (follow-up)

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: `fluxvale-bz4.1` (tokens), `fluxvale-bz4.2` (logo)
- Storybook docs: https://storybook.js.org/docs/get-started/install
- Storybook + Vite: https://storybook.js.org/docs/builders/vite
- Current components: `apps/web/src/components/ui/`

## Validation

- `npm run storybook` starts Storybook on port 6006
- Design Tokens story renders all colors, type, spacing
- Existing component stories load without errors
- `npm run build-storybook` produces a static build
- `npm run ci` still passes

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-17
- **Closed at:** 2026-06-17
- **Merged via:** PR #153
- **Outcome:** Storybook 10 installed with `@storybook/react-vite`, `addon-docs`, `addon-themes`. Design Tokens reference story (colors, typography, spacing, radius, gradient) with light/dark toggle via `withThemeByClassName`. Story stubs for Button (8 variants) and Spinner (3 sizes). Cleaned init bloat (Playwright, Chromatic, vitest browser). AGENTS.md documented.
