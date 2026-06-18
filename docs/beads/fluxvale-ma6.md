# beads Epic: ma6 — Design System Adoption

## Goal

Adopt the FluxVale "Flux Stream" design system (tokens + ~50-component library built under `fluxvale-bz4`) across every existing page and feature in `apps/web`, replacing hand-rolled markup and raw Tailwind color classes with brand components and semantic tokens.

## Context

The foundation epic (`fluxvale-bz4`) shipped the building blocks: design tokens (`apps/web/src/index.css`), the `Logo`, a ~50-component library in `apps/web/src/components/ui/`, and Storybook. Tokens (bz4.1), Logo (bz4.2), and Storybook (bz4.3) are closed; the component tickets bz4.4/.5/.6 are open but the components are already present in the library.

An audit on 2026-06-18 found the library is **~95% unused in the actual app.** Only `Spinner`, `Icon`, `Logo`, and (in a single spot) `Button`/`ConfirmDialog` in `features/pods/components/PodActions.tsx` are adopted. Every existing page still uses:
- Raw Tailwind color classes (`bg-white`, `text-gray-*`, `bg-red-50`, `border-gray-*`, …) — violates the semantic-token guideline and breaks dark mode.
- Hand-rolled duplicates: a local `StatCard` in `features/dashboard/StatsGrid.tsx`; a local `PodStatusBadge` duplicating `ui/Badge`.
- Raw `<input>`/`<select>`/`<label>`/`<button>` instead of `Input`/`Select`/`Field`/`Button`.

This epic is the **adoption phase**. It supersedes `fluxvale-bz4.7` ("Migrate existing pages & components to design tokens") — decomposing that one coarse ticket into per-page/per-flow sub-tasks.

## Decisions

### Structure
- **New dedicated epic** (rather than expanding `bz4.7` in place or adding siblings to `bz4`). Semantics: `bz4` = foundation (build the library); `ma6` = adoption (use the library). `bz4.7` is closed as superseded.
- **10 sub-tasks** at page/flow granularity (confirmed with engineer 2026-06-18). Per-component-category tickets were rejected as too coarse; per-form-control tickets rejected as too fine.
- `bz4.4/.5/.6` (Core/Form/Feedback components) are closed during `ma6.10` once verified — the components already exist in `src/components/ui/`. Any gaps (e.g. `PageHeader`, `AppShell`) are delivered under `ma6.1` / `ma6.9`.

### Sequencing
- **Enablers first** (`ma6.1` primitives + `ma6.2` token sweep) — these unblock all page migrations.
- **Pages in parallel** (`ma6.3`–`ma6.8`) after enablers — distinct files, low merge contention.
- **Stretch** (`ma6.9` app-shell) after dashboard + pod list — it wraps those pages.
- **Closeout** (`ma6.10`) last — verifies everything and closes `bz4.4/.5/.6`.

### Preserved during migration (non-goals)
- No behavioral changes — every migration must preserve current UX, copy, and flows.
- No new design tokens — consume what `bz4.1` shipped.
- No backend/API changes.
- Auth flows (OIDC + dev-login) untouched.

### Open decisions (to be resolved in `ma6.1`)
- **Icon strategy:** adopt `lucide-react` app-wide and migrate `Icon.tsx` usages, or keep both scoped. `lucide-react` already used by the new domain components; `Icon.tsx` is hand-rolled (15 icons).
- **Native `<select>` ↔ Radix `<Select>` mapping** for the Create Pod form (`ma6.7`) — Radix Select is non-native and does not support `multiple`. Needs a documented RHF `Controller` pattern.
- **`DeploymentStepper` fit** for the pod detail timeline (`ma6.8`) — only if the data shape matches a deploy timeline; otherwise keep as `DescriptionList`.
- **`bg-brand-gradient` usage** — reserved for hero/marketing (Home `ma6.3`, Login `ma6.4`). Dashboard stays on solid `primary` per bz4 decision.

## Sub-task Breakdown

| Issue | Task | Phase | Status |
|-------|------|-------|--------|
| `fluxvale-ma6.1` | Enabler: `Button asChild`/Link + `PageHeader` + icon strategy | 0 — Enabler | open |
| `fluxvale-ma6.2` | Design-token sweep (raw colors → semantic tokens) | 0 — Enabler | open |
| `fluxvale-ma6.3` | Marketing Home page (`pages/home.tsx`) | 1 — Pages | open |
| `fluxvale-ma6.4` | Login + 404 pages | 1 — Pages | open |
| `fluxvale-ma6.5` | Dashboard (StatsGrid, GettingStartedCard, DashboardHeader) | 1 — Pages | open |
| `fluxvale-ma6.6` | Pod list + PodCard/PodStatusBadge | 1 — Pages | open |
| `fluxvale-ma6.7` | Create Pod form (CreatePodForm + PodEnvVarEditor) | 1 — Pages | open |
| `fluxvale-ma6.8` | Pod detail (`pages/pods/[id].tsx`) | 1 — Pages | open |
| `fluxvale-ma6.9` | (Stretch) App-shell refactor: Sidebar + dark-mode toggle | 2 — Stretch | open |
| `fluxvale-ma6.10` | Cleanup & verification; close bz4.4/.5/.6 | 3 — Closeout | open |

### Dependency graph
```
        ┌── ma6.1 (primitives) ──┐
        │                        │
        ├── ma6.2 (token sweep) ─┤
        │                        ├──> ma6.3 (home)   ┐
        │                        ├──> ma6.4 (auth)   │
        │                        ├──> ma6.5 (dash) ──┤──> ma6.9 (shell, stretch) ──┐
        │                        ├──> ma6.6 (pods) ──┤                             │
        │                        ├──> ma6.7 (form)   │                             │
        │                        └──> ma6.8 (detail) ┘                             │
        │                                                                         │
        └──────────────────────────────────────────────────> ma6.10 (closeout) <──┘
```

## References

- Predecessor epic: `fluxvale-bz4` (Design System Foundation)
- Supersedes: `fluxvale-bz4.7` (closed)
- Component library: `apps/web/src/components/ui/`
- Tokens: `apps/web/src/index.css`, `apps/web/src/components/ui/tokens.stories.tsx`
- Design-intent prototypes: `apps/web/src/prototypes/{dashboard,marketing}.html`
- Pages: `apps/web/src/pages/{home,login,dashboard,404}.tsx`, `apps/web/src/pages/pods/{index,new,[id]}.tsx`

## Validation

Per sub-task, plus overall:
- `npm run ci` passes on every sub-task (lint, format, typecheck, test, build).
- No raw `bg-white` / `text-gray-*` / `bg-red-50` / `bg-green-*` / `bg-amber-*` / `bg-blue-*` / `bg-purple-*` / `border-gray-*` remain under `apps/web/src/{pages,features,components}` (excluding `components/ui/`) — gate enforced in `ma6.10`.
- Dark mode renders cleanly on every migrated page.
- `npm run build-storybook` succeeds; components render identically in the app and their stories.
- No behavioral regressions — existing page tests still pass.
- `bz4.4/.5/.6` closed by `ma6.10`.

## Completion

- **Status:** Planning
- **Started at:** 2026-06-18
- **Sub-tasks:** 0/10 complete
