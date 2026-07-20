# fluxvale-ii0 — Document Mimic test conventions + fix review-elixir's mocking advice

**Type:** task · **Priority:** P2 · **Parent:** — · **Source:** retro on `fluxvale-vfz.3` (PR #296)

## Goal

Make the repo's mocking conventions explicit in two places so the next agent (and the `review-elixir` skill) stop recommending the wrong thing — Mimic (not Mox/Bypass), `async: true` for Mimic tests, and it's fine to mock third-party modules.

## Context

Retro finding from the vfz.3 session (PR #296). Two concrete failures:

1. **`review-elixir` NIT 1 recommended `async: false`** ("match the K8s client convention") for the new Mimic test. Applying it broke Mimic's per-process stub ownership — 10 failures: `Stub cannot be called by the current process. Only the global owner is allowed.`, coverage cratered to 29.4%. The reviewer confused the K8s **Client** GenServer test (`async: false`, no Mimic) with the K8s **resource** Mimic tests (`async: true`). Real convention is the opposite.
2. **The plan was written as "Bypass unit tests"** before checking `mix.exs` and finding `:mimic` is the mock lib. Pivoted at impl time.

**Root cause discovered during planning:** the `review-elixir` SKILL.md Mocking section (lines 144-147) is itself wrong for this repo — it says "Avoid mocking — prefer DI", "use `Mox`", and "Never mock modules you don't own". FluxVale does the opposite on all three: it mocks heavily with Mimic, including third-party modules (`Kubereq`, `Req`, `File`). So the fix is a **rewrite** of that section, not just an async footnote.

## Decisions

- **One PR, two files.** Both edits are doc/convention changes from the same retro finding; the diff is tiny (~2 files, ~20 lines). No split.
- **No code, no tests, no CI subtlety** — this is docs + a skill markdown. Quality gate = `mix compile --warnings-as-errors` + `mix lint.ci` only (docs-only change; per quality-gate decision tree, "Documentation / skill files only" runs Step 5+6 — but since this touches `apps/platform/AGENTS.md` which lives under an app dir, also run platform `compile --warnings-as-errors` + `format --check-formatted` to satisfy the paths-filter gate).
- **Scope expansion vs the retro issue:** the review-elixir fix is a Mocking-section rewrite (Mox→Mimic, drop "never mock modules you don't own", add the async:true rule), not just the "async caution" the retro issue literally described.

## Scope

**In:**
- `apps/platform/AGENTS.md` — add a `### Mocking with Mimic` subsection under `## Test guidelines` (after Coverage Patterns): Mimic is the lib (`Mimic.copy/1` in `test_helper.exs` + `use Mimic` + `stub`/`expect`); do NOT add Bypass/Mox; mock third-party modules freely (Kubereq/Req/File); Mimic tests are `async: true`; reserve `async: false` for GenServer/Application-env tests (e.g. the K8s Client test), because `async: false` breaks Mimic's per-process stub ownership.
- `.agents/skills/review-elixir/SKILL.md` — rewrite the `3. **Mocking**` bullets (lines 144-147) to match the repo: use Mimic (not Mox); mocking third-party modules is normal here; **do not recommend changing a `use Mimic` module's `async:` flag** (Mimic tests are `async: true`; `async: false` breaks stub ownership).

**Out:**
- No code/test changes. No changes to other review-* skills (only review-elixir gave the wrong advice here).

## Validation

- `apps/platform/AGENTS.md` gains a `### Mocking with Mimic` subsection; `review-elixir` SKILL.md's Mocking bullets now reference Mimic (not Mox) and warn against `async: false` for `use Mimic` modules.
- Local gate (docs-only): `mix compile --warnings-as-errors` + `mix lint.ci` from `apps/platform` — clean. No source change, so no coverage/dialyzer run needed.
- Validation statement (retro Step 6): if both edits had been in place during vfz.3, the test module would have been `async: true` from the start AND `review-elixir` would not have issued the breaking NIT 1 → no Mimic failure; and Mimic would have been chosen up front → no Bypass detour.

## References

- Retro source: `docs/beads/fluxvale-vfz/fluxvale-vfz.3.md` (PR #296)
- Evidence — review-elixir NIT 1 + the `ArgumentError: Stub cannot be called by the current process` failure
- K8s Mimic test convention: `test/flux_vale/clients/k8s/resources/service_test.exs` (`async: true`, `use Mimic`)
- K8s non-Mimic exception: `test/flux_vale/clients/k8s/client_test.exs` (`async: false`, Application env)
- `test/test_helper.exs` — `Mimic.copy/1` registrations

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Closed at:** 2026-07-20
- **Merged via:** PR #300
- **Outcome:** Documented the repo's Mimic mocking convention in `apps/platform/AGENTS.md` and rewrote `review-elixir`'s Mocking section (was recommending Mox + "never mock modules you don't own"). Local gate green (docs-only); pending CI on PR #300.
