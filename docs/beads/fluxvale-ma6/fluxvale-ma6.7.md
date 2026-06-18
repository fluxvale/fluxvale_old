# beads Task: ma6.7 — Create Pod form

## Goal

Migrate the Create Pod form and Pod Env Var Editor to library form primitives. This is the single largest migration in the epic.

## Context

Seventh task of the Design System Adoption epic (`fluxvale-ma6`). The forms are entirely raw HTML controls:
- `features/pods/components/CreatePodForm.tsx` (~334 lines): react-hook-form + zod; raw `<input>`, `<select>`, `<label>`, `<button>`; a CPU slider; hand-rolled error styling.
- `features/pods/components/PodEnvVarEditor.tsx` (~185 lines): key/value rows with raw inputs and add/remove buttons.
- `pages/pods/new.tsx` wraps `CreatePodForm` in a hardcoded card.

Depends on `.1` (`Button`) and `.2` (token sweep).

## Decisions

- `CreatePodForm`: raw `<input>` → `ui/Input` (forwards ref — RHF `register` compatible); raw `<label>` + error → `ui/Field` + `FieldLabel` + `InlineError`; raw `<select>` → `ui/Select` (Radix — **verify `Controller` integration** for non-native select); CPU slider → `ui/Slider`; submit/cancel → `ui/Button`.
- `PodEnvVarEditor`: key/value rows → paired `ui/Input` + `ui/InlineError`; add/remove → `ui/Button variant="ghost"`.
- `pages/pods/new.tsx` wrapper card → `ui/Card`.
- **Native `<select>` ↔ Radix `<Select>` mapping:** Radix Select is not a native `<select>` and does not support `multiple`. If any field uses `multiple`, keep it native or use a different primitive. Document the RHF `Controller` pattern in the epic doc.

## Scope Boundaries

**IN scope:** `features/pods/components/{CreatePodForm,PodEnvVarEditor}.tsx`, `pages/pods/new.tsx`, and tests.
**OUT of scope:** Changes to the zod validation schema (preserve all rules); backend API changes.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button), `.2` (token sweep)
- Form files: `apps/web/src/features/pods/components/{CreatePodForm,PodEnvVarEditor}.tsx`

## Validation

- `pages/pods/new.test.tsx` and any form unit tests pass.
- RHF `register`/`Controller` works with `ui/Input`/`ui/Select`.
- Keyboard a11y preserved (Radix primitives help).
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
