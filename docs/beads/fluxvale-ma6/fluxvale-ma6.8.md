# beads Task: ma6.8 — Pod detail page

## Goal

Migrate the Pod detail page (`apps/web/src/pages/pods/[id].tsx`, ~297 lines) to library components.

## Context

Eighth task of the Design System Adoption epic (`fluxvale-ma6`). The detail page is the most markup-heavy page — multiple card panels, three `<dl>` description lists, a hand-rolled breadcrumb, env-var reveal toggles, and status/warning boxes.

Depends on `.1` (`Button asChild`, `PageHeader`, `Breadcrumbs` already exists) and `.2` (token sweep).

## Decisions

- "← Back to Pods" link → `ui/Breadcrumbs` (with `renderItem` for router `<Link>`); add Pod name as current crumb.
- Three `<dl>` blocks (Configuration, Resources, Timeline) → `ui/DescriptionList`.
- Multiple card panels → `ui/Card` + slots.
- Env var reveal (`EnvVarValue` with eye toggle) → evaluate `ui/CopyField` (has `mask` + reveal for secrets) — use for sensitive values; plain values can stay as `DescriptionList` entries.
- Status indicators → `ui/Badge`; error/warning boxes → `ui/Alert`.
- Timeline panel → evaluate `ui/DeploymentStepper`; if the data shape does not match a deploy timeline, defer and keep as a `DescriptionList`.

## Scope Boundaries

**IN scope:** `pages/pods/[id].tsx` and its test.
**OUT of scope:** New detail-page sections; real log streaming UI (the `LogViewer` domain component exists but wiring to a log stream is a separate feature).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, PageHeader, Breadcrumbs), `.2` (token sweep)
- Target file: `apps/web/src/pages/pods/[id].tsx`

## Validation

- `pages/pods/[id].test.tsx` passes.
- Breadcrumbs navigate back to `/pods`; description lists render all fields; copy-field masks/reveals secrets.
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
