# beads Task: ma6.10 — Cleanup & verification

## Goal

Final closeout: delete lingering duplicates, verify and close `fluxvale-bz4.4/.5/.6`, run an end-to-end dark-mode and Storybook-consistency check.

## Context

Closeout task of the Design System Adoption epic (`fluxvale-ma6`). Once the per-page migrations (`.3`–`.8`) land, the foundation tickets `bz4.4` (Core UI), `bz4.5` (Form/layout), `bz4.6` (Feedback) should be verifiably complete (the components already exist in `apps/web/src/components/ui/`) and closed. Any remaining raw-markup duplicates are removed.

Depends on all other sub-tasks (`.1`–`.9`).

## Decisions

- **Verification sweep results (pre-implementation):**
  - Raw color classes: **0 hits** outside `components/ui/`/`prototypes/`/`*.stories.tsx` — the `.2` token sweep held across all page migrations.
  - Local duplicates already removed by `.5` (local `StatCard`) and `.6` (raw `PodStatusBadge`).
  - Deprecated `Icon`: **one remaining consumer** — `components/OfflineNotification.tsx` (`name="wifi-off"`). (`pages/home.tsx`'s `<Icon>` is a false positive — a local lucide variable.)
- **Migrate the last `Icon` consumer:** `OfflineNotification` `Icon name="wifi-off"` → `lucide-react` `WifiOff`; drop the deprecated import + its `no-restricted-imports` eslint-disable. (Its test asserts only text, so unaffected.)
- **Delete `components/ui/Icon.tsx`** (no co-located stories/test) once the migration lands and `rg "@/components/ui/Icon"` returns 0.
- **Close `bz4.4/.5/.6`** — their deliverables all exist in `src/components/ui/` (Core/Form-layout/Feedback); close each with a note that they were verified built and adopted via `ma6`.
- **Dark-mode / Storybook verification:** `npm run build-storybook` must succeed; dark mode is verified structurally (all pages use semantic tokens, no raw colors; `.dark` toggled by the `.9` shell).

## Scope Boundaries

**IN scope:** Verification sweeps, closing `bz4.4/.5/.6`, removing final duplicates.
**OUT of scope:** New components or pages.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: all other sub-tasks (`.1`–`.9`)
- Closes: `fluxvale-bz4.4`, `fluxvale-bz4.5`, `fluxvale-bz4.6`
- Tokens reference: `apps/web/src/components/ui/tokens.stories.tsx`

## Validation

- Raw color-class sweep: **0 hits** outside `components/ui/`/`prototypes/`/`*.stories.tsx`.
- Deprecated `Icon`: sole remaining consumer (`OfflineNotification`) migrated to `lucide-react` `WifiOff`; `components/ui/Icon.tsx` deleted; `rg "@/components/ui/Icon"` returns **0**.
- `npm run build-storybook` succeeds.
- typecheck, lint (0 errors), format:check, build all green; full web suite **419/419, 0 unhandled errors**; quality-gate verdict READY TO COMMIT; codecov/patch clean (OfflineNotification fully covered).
- `bz4.4`, `bz4.5`, `bz4.6` closed (components verified built + adopted).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-19
- **Closed at:** 2026-06-19
- **Merged via:** PR #168
- **Branch:** `ma6.10-cleanup-closeout`
- **Automated review:** 1 LOW finding — removed the now-dead `no-restricted-imports` eslint rule (Icon module is gone) and updated the `AGENTS.md` icons note. CI + codecov/patch re-green.
- **Outcome:** Deprecated `Icon` fully removed (last consumer `OfflineNotification` → `lucide` `WifiOff`); zero raw color classes remain; `build-storybook` succeeds; `bz4.4/.5/.6` closed. **Completes the `fluxvale-ma6` epic.**
