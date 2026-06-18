# beads Task: ma6.10 — Cleanup & verification

## Goal

Final closeout: delete lingering duplicates, verify and close `fluxvale-bz4.4/.5/.6`, run an end-to-end dark-mode and Storybook-consistency check.

## Context

Closeout task of the Design System Adoption epic (`fluxvale-ma6`). Once the per-page migrations (`.3`–`.8`) land, the foundation tickets `bz4.4` (Core UI), `bz4.5` (Form/layout), `bz4.6` (Feedback) should be verifiably complete (the components already exist in `apps/web/src/components/ui/`) and closed. Any remaining raw-markup duplicates are removed.

Depends on all other sub-tasks (`.1`–`.9`).

## Decisions

- Confirm all local duplicates are gone: local `StatCard` (removed in `.5`), `PodStatusBadge` (removed in `.6`), any lingering raw markup.
- Verify `bz4.4/.5/.6` deliverables exist in `src/components/ui/` and close them. Note any gaps (e.g. `PageHeader`/`AppShell` delivered under `.1`/`.9`) in their close notes.
- Dark-mode E2E: walk every page in light + dark; compare against the Storybook `Foundation/Design Tokens` reference.
- Storybook↔app consistency: components used in the app render identically to their stories.
- Grep gate: `rg "bg-white|text-gray-|bg-red-50|bg-green-|bg-amber-|bg-blue-|bg-purple-|border-gray-" apps/web/src/{pages,features,components}` returns 0 hits outside `components/ui/` (with documented exceptions only).

## Scope Boundaries

**IN scope:** Verification sweeps, closing `bz4.4/.5/.6`, removing final duplicates.
**OUT of scope:** New components or pages.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: all other sub-tasks (`.1`–`.9`)
- Closes: `fluxvale-bz4.4`, `fluxvale-bz4.5`, `fluxvale-bz4.6`
- Tokens reference: `apps/web/src/components/ui/tokens.stories.tsx`

## Validation

- All of the above green.
- `npm run ci` passes; `npm run build-storybook` succeeds.
- `bz4.4`, `bz4.5`, `bz4.6` closed.

## Completion

- **Status:** Open
- **Claimed at:** —
