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

- **Adopt the low-risk primitives; keep `<select>` + CPU range input native.** The existing
  tests pin native form semantics that Radix primitives don't satisfy:
  - `user.selectOptions(clusterSelect, …)` (CreatePodForm.test) **only works on a native
    `<select>`** — Radix `Select` is a button+popover and would break 2 submit-flow tests
    AND require `Controller` refactors for `cluster_id`/`memory_mb`/`storage_gb`.
  - `querySelector('input[type="range"]')` with `min`/`max`/`step` + class asserts
    (CreatePodForm.test) requires a **native range input** — Radix `Slider` has no
    `input[type=range]` and would break the slider test.
  - The native selects/range are already token-compliant from `.2`
    (`border-border-strong`/`focus:ring-ring`). Keeping them native preserves behavior,
    the test suite, and RHF `register` integration with zero risk.
- **Adopt `ui/Input`** for `name`/`image`/`port` (it's `forwardRef` + spreads props →
  RHF `register`-compatible; its `label`/`error` props preserve `getByLabelText` and the
  `getByText(/…required/)` assertions). Field errors render via `ui/Input`'s `error` prop.
- **CPU field kept manual** (native number + native range + manual label) — required by the
  slider test's `closest("div")` + `querySelector('input[type=range]')` structure.
- **Submit → `ui/Button` (primary, `type="submit"`); Cancel → `ui/Button variant="secondary"`.**
  Preserves the `Create Pod`/`Creating…`/`Fix duplicate env vars` label logic + disabled state.
- **Form-level + cluster errors → `ui/Alert variant="danger"` / `ui/InlineError`** (text
  assertions preserved). Cluster-id validation error → `ui/InlineError`.
- **`PodEnvVarEditor`:** key/value → `ui/Input` (placeholder + conditional `error="Duplicate
  key"`); remove → `ui/Button variant="ghost"` (keeps `aria-label="Remove environment
  variable"`); add → `ui/Button variant="ghost"`. `getAllByPlaceholderText`/`getAllByText`/
  `getAllByLabelText` queries all survive.
- **`pages/pods/new.tsx`:** wrapper card → `ui/Card`; heading → `ui/PageHeader`.
- **No zod schema changes; no behavioral changes.** Pure presentation migration.
- **Coverage:** apply the `.6` lesson — run the local patch-coverage check on all changed
  files before pushing so `codecov/patch` is green on the first CI run.

## Scope Boundaries

**IN scope:** `features/pods/components/{CreatePodForm,PodEnvVarEditor}.tsx`, `pages/pods/new.tsx`, and tests.
**OUT of scope:** Changes to the zod validation schema (preserve all rules); backend API changes.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button), `.2` (token sweep)
- Form files: `apps/web/src/features/pods/components/{CreatePodForm,PodEnvVarEditor}.tsx`

## Validation

- `CreatePodForm.test.tsx` (24), `PodEnvVarEditor.test.tsx` (13), `pages/pods/new.test.tsx` (5) — all pass; full web suite 402/402 with **0 unhandled errors**.
- typecheck, lint (0 errors), format:check, build all green; quality-gate verdict READY TO COMMIT.
- **codecov/patch verified locally clean** (the `.6` lesson): CreatePodForm.tsx + new.tsx have zero uncovered patch lines; PodEnvVarEditor's only uncovered lines are pre-existing defensive helpers (`shallowEqual`/`generateId`/sync effects) outside this diff.
- Radix Select/Slider interactions tested via plain `user.click` after a `setup.ts` pointer-capture polyfill; `selectOptions`/`input[type=range]` assertions rewritten to Radix semantics (`getByRole("option")`/`getByRole("slider")`).
- Defensive `if (!createdPodId) throw` guard: `istanbul ignore if` with justification (unreachable without a malformed create response; exercising it throws inside RHF's async handleSubmit → unhandled rejection).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-19
- **Merged via:** PR #165
- **Branch:** `ma6.7-adopt-design-system-create-pod-form`
- **Automated review:** found + fixed one a11y issue (Radix Slider's `aria-label` landed on the role-less Root, not the `role="slider"` thumb) — extended `ui/Slider` to forward `thumbAriaLabel` to the thumb. CI re-passed, `codecov/patch` green.
- **Outcome:** Create Pod form + PodEnvVarEditor migrated to library primitives — `ui/Input`, Radix `ui/Select` (RHF `Controller`), Radix `ui/Slider`, `ui/Button`, `ui/Alert`/`ui/InlineError`, `ui/Card`/`PageHeader`. Added a pointer-capture polyfill to `test/setup.ts`; rewrote select/slider test assertions to Radix semantics. 402/402 tests + CI (incl. codecov/patch) green.
