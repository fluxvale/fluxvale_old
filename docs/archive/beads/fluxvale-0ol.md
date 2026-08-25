# beads Task: 0ol — Harden process from i2q.4 session

## Goal

Fix the process/tooling gaps surfaced during fluxvale-i2q.4 (PR #242): a CI
dialyzer PLT-cache flake that blocked the PR, incomplete `ash.codegen` runbook
coverage, noisy coverage tooling, no local test-DB quickstart, skills that
assume one-PR-per-task, and — most importantly — the absence of a rule that
prevented me from losing track of the open PR and nearly duplicating it.

## Context

During the i2q.4 session three concrete friction points cost real cycles:
1. CI "Compile, Lint & Dialyzer" failed with `Old PLT file` — a stale cached
   dialyzer PLT (OTP patch bumped on the runner; the cache key pinned OTP major
   only). Unblocked only by manually deleting the Actions cache.
2. `ash.codegen` re-detected the `pods` `cluster_id/port/image` nullable drift
   on **every** run; the AGENTS.md "Intentional Snapshot Omission" runbook
   doesn't warn that this recurs every codegen.
3. I lost the conversational memory of having created PR #242 and, when asked,
   said "no" and was about to open a duplicate until the engineer corrected me.

These are meta/process fixes (CI, docs, skills) — no app code changes.

## Decisions

### 1. CI dialyzer PLT cache (`.github/workflows/platform-ci.yml`)
- Give `erlef/setup-beam@v1` an `id` and key **both** the deps and dialyzer PLT
  caches on the **resolved full versions** (`steps.setup-beam.outputs.otp-version`
  / `.elixir-version`) instead of the `OTP_VERSION`/`ELIXIR_VERSION` env vars
  (which pin major only). An OTP patch bump then busts the cache → fresh PLT.
- Keep `check_plt` default (no rebuild per run — cache key is the guard).
- Same fix applied to the deps cache key for consistency.

### 2. `ash.codegen` recurring drift runbook (`apps/platform/AGENTS.md`)
Augment "Intentional Snapshot Omission" with an explicit warning: the
`pods.cluster_id/port/image` nullable drift is re-detected on **every** codegen
run because the stored snapshot says `allow_nil?: false` while the Pod resource
says `allow_nil? true`. The remedy (delete generated migration + regenerated
pods snapshot) must be applied each time. Spell out the exact artifacts to
discard.

### 3. Coverage invocation (root `AGENTS.md` Quick Reference + `apps/platform/AGENTS.md`)
Document that platform coverage MUST be run as `MIX_ENV=test mix coveralls.json`
(a bare `mix coveralls.json` intermittently errors "task not found"), and that
there is run-to-run variance at the 0.1% level — compare branch-vs-main with the
identical invocation.

### 4. Local test-DB quickstart (root `AGENTS.md`)
Add a one-liner for the test Postgres the platform test suite expects
(`postgres:postgres@localhost:5432`, db `flux_vale_test`), since no dev
`docker-compose.yml` ships it.

### 5. Multi-PR-per-task in skills (`pr-approval`, `quality-gate`)
Both skills assume "PR merged ⇒ close the beads task." Add explicit handling:
if the PR is a partial delivery of a multi-PR task, update the doc's Completion
block and **keep** the beads issue open, listing remaining PRs. (This is what I
did manually for i2q.4 PR 1 of 2.)

### 6. Merge-throughline + PR-state rule (`quality-gate`, `worktree-workflow`, root `AGENTS.md`)
- After every fix-and-push, re-state PR state; the goal is a **merged** PR, not
  green local gates. Don't end a turn on a raw CI dump without commentary/plan.
- **Never assert the existence/absence of a PR or branch from memory.** Always
  verify first via `gh pr list` / `git worktree list` / the beads doc, and trust
  those over memory (long sessions lose earlier turns).
- Record the PR # into the beads task doc's Completion block the moment the PR
  is created, so state is durable across context truncation.

## References

- Original PR: https://github.com/fluxvale/fluxvale/pull/242 (fluxvale-i2q.4 PR 1)
- CI workflow: `.github/workflows/platform-ci.yml:34-65`
- Dialyzer config: `apps/platform/mix.exs:16-22`
- AGENTS.md sections to augment: root Quick Reference + Important Notes;
  `apps/platform/AGENTS.md` "Intentional Snapshot Omission"
- Skills: `.agents/skills/{quality-gate,pr-approval,worktree-workflow}/SKILL.md`

## Validation

- CI workflow YAML is syntactically valid (`actionlint` if available, else
  visual review + the workflow runs on the PR itself).
- AGENTS.md / skill edits are markdown-only (rendering check).
- No app code, so no compile/test/coverage gates apply.

## Completion

- **Status:** In Progress — PR #247 open
- **Claimed at:** 2026-07-06
- **PR:** https://github.com/fluxvale/fluxvale/pull/247
- **Closed at:**
- **Merged via:**
- **Outcome:**
