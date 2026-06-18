# Task: Amber design system + full component library

**Beads:** `fluxvale-e1l` (P1, in_progress)

## Goal
Migrate `apps/web` from the inherited indigo→violet→cyan brand to the Flux Stream **amber** identity, fix the existing `Button` token violation, ship a complete Radix-based component library, add the HTML prototypes to Storybook, and wire dark mode across the library.

## Context
The Open Design exploration produced an amber "Flux Stream" brand system and ~40 component designs as standalone HTML. The production `apps/web` (React 19 + Tailwind v4 + Storybook 10) was on a different indigo palette with only 5 primitives (Button, Logo, Spinner, ConfirmDialog, Icon). This work reconciles the two: amber everywhere + a real, typed, accessible component library that Claude Code can extend.

## Decisions
- **Brand → amber** (`oklch` ramp, brand-500 = `oklch(72% 0.17 55)`, brand-600 darkened to L=60% for white-text contrast). Status greens (hue ~150) kept separate so Running/healthy reads distinct from the amber primary.
- **Radix Primitives** chosen over hand-rolled overlays/menus — gives focus-trap, escape, click-outside, roving-keyboard for free across Dialog/Tooltip/Popover/DropdownMenu/Select/Accordion/etc. Token-driven, so amber applies unchanged.
- **Semantic tokens only** — raw `indigo-*` swept out of all 12 affected pages/features; `Button` fixed from `bg-indigo-600` → `bg-primary`. Zero residual brand hex in `src`.
- **Prototypes in Storybook** via `staticDirs` + iframe stories (`Pages.stories.tsx`), isolated from the React app so the HTML stays directly editable.
- **Dark mode**: only neutrals flip; amber brand-500 holds in both modes. Storybook toolbar is wired via `withThemeByClassName` from `@storybook/addon-themes` (default `parentSelector: "html"`, toggles `.dark`), plus a preview-only `.storybook/preview.css` that forces the Storybook canvas (`.sb-show-main` / `.docs-story`) onto the `--surface` token with `!important` so the chrome recolors with the theme. The earlier "unreliable" experience was a self-inflicted collision between a hand-rolled `globalTypes.theme` + `useEffect` decorator and the addon's own `theme` global — removing the custom machinery fixed it.
- **Story typing**: render-only showcase stories include baseline `args` because `StoryObj<typeof meta>` requires `args` when a component has required props. Components extending `HTMLAttributes` `Omit` colliding DOM handlers (`onSelect`/`onChange`/`title`) to avoid `TS2430`.

## Scope shipped
- 38 new primitives + FluxVale-domain components (Forms, Overlays, Feedback, Data, Navigation, domain: LogViewer/ResourceGauge/UsageMeter/RegionPicker/AppCatalogCard/PlanCard/DeploymentStepper/CopyField).
- `ConfirmDialog` token fix (the one dark-mode gap).
- Prototype dark-mode blocks. The `Theme/DarkMode` coverage canvas (`DarkMode.stories.tsx`) was removed once the toolbar reliably flipped every component canvas — it was redundant.
- Prototype pages (`dashboard.html` / `marketing.html`) are theme-toggleable from the Storybook toolbar: `Pages.stories.tsx` reads the `theme` global (via `useGlobals()` inside the story `render`) and `postMessage`s it to the nested iframe, which applies its `data-theme`. The prototypes' own floating toggle still works standalone.
- `AGENTS.md` updated (brand, dark mode, component-library conventions).

## References
- Branch: `feat/amber-design-system-component-library`
- Prior PRs: #152 (token foundation), #153 (Storybook), #154 (Logo)
- Quality gates: `format:check` ✓, `lint` 0 errors ✓, `typecheck` ✓, `build` (`tsc -b`) ✓, `test:coverage` 222/222 ✓

## Open items
- ~~New components have no unit tests yet~~ — **resolved**: all 46 primitives now have unit tests (367/367 passing); weighted coverage 92.64%.
- Follow-up: wire primitives into real pages (LogViewer into pod detail, ResourceGauge/UsageMeter into dashboard, DeploymentStepper into deploy flow, Command behind ⌘K).

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-18
- **Merged via:** PR #156
- **Outcome:** Amber "Flux Stream" brand migrated across `apps/web`; 46 Radix-based primitives shipped with full Storybook stories; Storybook dark mode fixed (`withThemeByClassName` + canvas-recolor `preview.css`) and prototype pages made theme-toggleable via `postMessage`; unit tests added for all primitives. Weighted web coverage 92.64% (+3.10% vs main), all CI checks green including `codecov/patch`.
- **Note:** the beads issue `fluxvale-e1l` referenced here was not present in the shared (synced) beads DB at merge time — reconcile tracking on the originating machine (the related shared epic is `fluxvale-bz4`).
