# Task: Amber design system + full component library

> **Note:** `bd` (beads) was not available in the agent's shell, so this work is
> not yet linked to a beads issue. Create/claim a beads issue and rename this
> file to `fluxvale-<id>.md` (or move under an epic dir) when `bd` is set up.

## Goal
Migrate `apps/web` from the inherited indigo→violet→cyan brand to the Flux Stream **amber** identity, fix the existing `Button` token violation, ship a complete Radix-based component library, add the HTML prototypes to Storybook, and wire dark mode across the library.

## Context
The Open Design exploration produced an amber "Flux Stream" brand system and ~40 component designs as standalone HTML. The production `apps/web` (React 19 + Tailwind v4 + Storybook 10) was on a different indigo palette with only 5 primitives (Button, Logo, Spinner, ConfirmDialog, Icon). This work reconciles the two: amber everywhere + a real, typed, accessible component library that Claude Code can extend.

## Decisions
- **Brand → amber** (`oklch` ramp, brand-500 = `oklch(72% 0.17 55)`, brand-600 darkened to L=60% for white-text contrast). Status greens (hue ~150) kept separate so Running/healthy reads distinct from the amber primary.
- **Radix Primitives** chosen over hand-rolled overlays/menus — gives focus-trap, escape, click-outside, roving-keyboard for free across Dialog/Tooltip/Popover/DropdownMenu/Select/Accordion/etc. Token-driven, so amber applies unchanged.
- **Semantic tokens only** — raw `indigo-*` swept out of all 12 affected pages/features; `Button` fixed from `bg-indigo-600` → `bg-primary`. Zero residual brand hex in `src`.
- **Prototypes in Storybook** via `staticDirs` + iframe stories (`Pages.stories.tsx`), isolated from the React app so the HTML stays directly editable.
- **Dark mode**: only neutrals flip; amber brand-500 holds in both modes. Storybook toolbar flips `.dark` on `<html>` via a `preview.ts` decorator (the `withThemeByClassName` addon was unreliable in the SB10 iframe).
- **Story typing**: render-only showcase stories include baseline `args` because `StoryObj<typeof meta>` requires `args` when a component has required props. Components extending `HTMLAttributes` `Omit` colliding DOM handlers (`onSelect`/`onChange`/`title`) to avoid `TS2430`.

## Scope shipped
- 38 new primitives + FluxVale-domain components (Forms, Overlays, Feedback, Data, Navigation, domain: LogViewer/ResourceGauge/UsageMeter/RegionPicker/AppCatalogCard/PlanCard/DeploymentStepper/CopyField).
- `ConfirmDialog` token fix (the one dark-mode gap).
- Prototype dark-mode blocks + `DarkMode.stories.tsx` coverage canvas.
- `AGENTS.md` updated (brand, dark mode, component-library conventions).

## References
- Branch: `feat/amber-design-system-component-library`
- Prior PRs: #152 (token foundation), #153 (Storybook), #154 (Logo)
- Quality gates: `format:check` ✓, `lint` 0 errors ✓, `typecheck` ✓, `build` (`tsc -b`) ✓, `test:coverage` 222/222 ✓

## Open items
- New components have **no unit tests** yet (coverage config has `all` off, so they don't currently count against the percentage — but they should be tested in a follow-up).
- `bd`/beads issue + Rust coverage-baseline comparison not runnable in this shell (bd not installed; no `.coverage-baseline.json`). Recommend seeding a baseline after `bd bootstrap`.
