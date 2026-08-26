---
name: quality-gate
description: Enforces GitHub issue tracking, branch safety, quality gates, coverage checks, issue/board updates, automated code review, and documentation sync before git commit/push in the FluxVale monorepo. Automatically pushes branch and creates PR when all gates pass.
when_to_use: Activate when the user asks to commit, push, create a PR, make a PR, or finish work, or at the end of any session with code changes.
---

# Quality Gate

This skill guides you through a complete quality gate checklist for the FluxVale monorepo. **Never commit or push without running this checklist first.**

## When to Use

Load it before any git mutation (commit, push, PR creation) and when ending any session with changes — the frontmatter's `when_to_use` lists trigger phrases. **Proactive loading:** if you are about to perform a git mutation and this skill has not loaded, load it yourself; do not wait for the exact trigger words.

## Quick Routing

On `main`? Create a worktree first (Step 0a) — the Rust gate script also enforces this. Every change type needs an issue (Step 0b). Then route by change type:

| Change type | Gates to run | Then |
|---|---|---|
| Code (`lib/`, `src/`, infra as code) | Full checklist, Steps 1–7 | 8 → 9 → 10 → 11 |
| CI/infra/utility (`.github/workflows/**`, `priv/scripts/**`, `Dockerfile*`, `Makefile`) — triggers CI's paths-filter but not compiled/tested code | Compile + format only (no dialyzer, coverage, Postgres): `mix compile --warnings-as-errors` + `mix format --check-formatted` (platform) and/or `npm run typecheck` + `npm run lint` (web), per the paths-filter that fired | 8 → 9 → 11 |
| Docs/skills only (`AGENTS.md`, `README`, `*.md`, `.agents/skills/**`, `docs/**`) | Steps 5 + 6 only | 8 → 9 → 10 → 11 |

Any red anywhere → fix first, then retry from the failing step.

## Step 0: Branch Safety Check

**Never commit directly to `main`.** All work must happen on a feature branch, in a worktree (see the `worktree-workflow` skill). The main working copy should stay at `origin/main` and never carry task changes.

### 0a: Check Current Branch

```bash
git branch --show-current
```

- **If on `main`:** A worktree should have been created at task start (see `task-planning` Step 0b). If you find yourself on `main` with uncommitted task work, move it into a worktree now:

  ```bash
  git worktree add ../fluxvale-<N> -b <N>-<short-slug> origin/main
  cd ../fluxvale-<N>
  ```

- **If on a feature branch inside the main working copy (not a worktree):** Allowed only for a truly trivial one-line edit. For real work, prefer a worktree so another agent can work in parallel. Load the `branch-hygiene` skill for the naming rules that still apply.
- **Never create a branch from another feature branch** — always branch off `origin/main`.

### 0b: GitHub Issue Requirement — All Work Must Be Tracked

**Every unit of work MUST have a corresponding GitHub issue.** No exceptions.

Before creating a branch, verify you have an issue:

```bash
gh issue list --repo fluxvale/fluxvale --state open    # see available work
gh issue view <N>                                      # view issue details
```

If you already have an issue for this work, assign it and use its number as the branch name:

```bash
gh issue edit <N> --add-assignee @me
```

If there is **no issue** for the current work:

1. **Create one immediately:**

   ```bash
   gh issue create --repo fluxvale/fluxvale \
     --title "<short description>" --label <p0|p1|p2|p3> \
     --body "<one-paragraph context>"
   ```

2. **Assign it and move its board card to In Progress** (`gh project item-add 1 --owner fluxvale --url <issue-url>`, then `gh project item-edit … --single-select-option-id <in-progress>`).

3. **Then proceed to create the branch.**

**Do not write a single line of code until the work is tracked in a GitHub issue.** This rule exists so that:

- Work history is searchable and auditable (by humans and agents)
- Context is preserved for future engineers
- The roadmap (board) reflects reality
- Pull requests can reference and close the issue that motivated them (`Fixes #N`)

### 0c: Branch Naming

**Use the GitHub issue number plus a short description as the branch name.** Branches are created with `git worktree add` (see Step 0a / `worktree-workflow`); the naming rules below still apply.

Use the issue number followed by a short kebab-case slug (`435-foo` → issue #435):

```bash
git worktree add ../fluxvale-435 -b 435-add-quality-gate-agent-skill origin/main
git worktree add ../fluxvale-14   -b fix/14-magic-link-auth origin/main   # optional type prefix
git worktree add ../fluxvale-pm-x -b pm/update-roadmap origin/main        # PM-only work (no code)
```

Allowed code-branch prefixes: `feat/`, `fix/`, `chore/`, `docs/`, `refactor/`, `test/`, `infra/`. PM-only branches (roadmaps, epic restructures — no code) use `pm/`.

### 0d: Verify Branch is Up to Date

```bash
git fetch origin
git status
```

**Check for divergence from origin/main** — if other PRs merged during your work session, your worktree's base is stale and `git diff origin/main` will show files you didn't touch:

```bash
# If this prints a commit other than origin/main, your worktree diverged
git log --oneline -1 $(git merge-base HEAD origin/main)
```

If the merge-base is behind `origin/main`, catch up before running gates (a stale base makes the diff and coverage comparison wrong). **Use `git rebase origin/main`, never a bare `git pull --rebase`** — after the first explicit push, the branch tracks its own remote ref, not main (worktree-workflow Step 4, "Syncing-with-main gotcha"). For uncommitted changes: `git stash push -u`, rebase, `git stash pop` — resolve conflicts, then recompile/retest.

### 0e: Verify PR/Branch State From Tooling, Never Memory

**Never assert PR/branch state from memory** — long sessions lose earlier turns. Canonical rule + verification commands: root `AGENTS.md`, "Agent State Discipline". Operationally: if a PR already exists for this branch, **use it** (push follow-ups, never a duplicate) and record state per Step 8c the moment a PR exists.

## Step 1: Detect Changed Apps

First, determine what changed relative to `main`:

```bash
git diff --name-only origin/main...HEAD
```

Also check unstaged/uncommitted changes:

```bash
git status --short
```

Categorize every changed path:

| Pattern                                           | App/Area                  |
| ------------------------------------------------- | ------------------------- |
| `apps/platform/**`                                | Platform (Elixir/Phoenix) |
| `apps/web/**`                                     | Web (React/Vite)          |
| `infra/**/*.tf`, `infra/**/*.tfvars`, `mise.toml` | Infra (OpenTofu)          |
| `infra/helm/**`                                   | Infra (Helm)              |
| `infra/kubernetes/templates/**`                   | Infra (K8s)               |
| `AGENTS.md`, `apps/**/AGENTS.md`                  | Agent docs                |
| `README.md`, `docs/**`                            | Human docs                |

## Step 2: Review Generated Migrations

If `apps/platform/priv/repo/migrations/` contains new or modified files in the diff, **review them before running quality gates.** Auto-generated migrations from `ash.codegen` can silently undo data integrity constraints on unrelated tables.

### 2a: Detect New/Changed Migrations

```bash
git diff --name-only origin/main...HEAD -- 'apps/platform/priv/repo/migrations/'
```

If no migrations changed, skip to Step 3.

### 2b: Review Checklist

For each new or modified migration file:

1. **Scope check**: Does the migration only touch tables related to the PR's purpose? If it modifies unrelated tables (e.g., an OIDC PR touching the `pods` table), investigate why.

2. **Null constraint changes**: Search for `modify ... null: true` — this makes a previously NOT NULL column nullable. Verify this is intentional and documented:

   ```bash
   git diff origin/main...HEAD -- 'apps/platform/priv/repo/migrations/' | grep -n 'null: true'
   ```

3. **Deleted guardrail migrations**: Check if any existing migration files were deleted. If a migration with a moduledoc explaining a data integrity constraint was removed, the new migration may have been auto-generated to undo it. Restore the guardrail and make the new migration a no-op if needed.

4. **Resource snapshot consistency**: Ensure new migrations have corresponding snapshot files in `priv/resource_snapshots/`.

### 2c: Remediation

If issues are found:

- **Unintended null constraint change**: Edit the migration to be a no-op (empty `up`/`down` returning `:ok`) with a moduledoc explaining why. Restore any deleted guardrail migrations.
- **Missing snapshots**: Run `mix ash.codegen` again and verify only the expected snapshots are generated.
- **Unrelated table changes**: Likely a side effect of `ash.codegen`. Make those parts of the migration a no-op.

**Do not proceed past this step until all migration issues are resolved.**

## Step 3: Run Quality Gates

Run checks **only for apps that had changes**. If no code changes in an app, skip its gates.

> ⚠️ **Run from the right directory.** `mix` commands (`format`, `lint.ci`, `coveralls.json`, `compile`) **must run from `apps/platform`** — there is no `.formatter.exs` or `mix.exs` at the repo root, so `mix format` / `mix coveralls.json` **error at the root**. A failed command earlier in a `&&`-chain silently skips everything after it, so don't blindly chain `mix format && mix coveralls.json`; run coveralls as the **last** step. See Step 4 for the workspace-root CWD the Rust quality-gate script needs.

### Platform Quality Gates

```bash
cd apps/platform
MIX_ENV=test mix deps.get --only test
mix compile --warnings-as-errors
mix lint.ci
mix dialyzer
MIX_ENV=test mix coveralls.json
```

**Failure conditions:**

- `compile --warnings-as-errors` exits non-zero
- `lint.ci` (formatter or credo) exits non-zero
- `dialyzer` exits non-zero
- `coveralls.json` exits non-zero

**Post-gate check — OpenAPI types:** If you added or changed any Ash resource attribute with `public? true`, you **must** regenerate `apps/web/src/api/types.ts` before committing, or CI's `types-staleness` check will fail. Run from a clean build (see root AGENTS.md "Regenerate from a clean build"):

```bash
cd apps/platform && mix clean && mix compile
cd ../web && npm run generate-types
```

### Web Quality Gates

```bash
cd apps/web
npm ci
npm run lint
npm run format:check
npm run typecheck
npm run test:coverage
npm run build
```

**Failure conditions:**

- Any of the above exits non-zero

**Re-run after edits.** If you edit any file after running these gates — e.g. to fix test failures, address code review feedback, or apply an automated-review fix — re-run **all** gates before committing. The common failure mode is: write code → run gates → tests fail → fix tests → commit without re-running `format:check` → CI catches a formatting issue that was already fixed locally. A follow-up "fix prettier" commit costs a CI cycle and re-triggers the engineer's review.

### Infrastructure Quality Gates

Check based on what changed:

- **OpenTofu files changed** (`**/*.tf`, `**/*.tfvars`):

  ```bash
  cd infra/opentofu/local  # or relevant workspace
  tofu fmt -check -recursive
  tofu validate
  ```

- **Helm values changed** (`infra/helm/**`):

  ```bash
  helm lint <chart-path>
  ```

- **K8s templates changed** (`infra/kubernetes/templates/**`):
  Validate YAML syntax (e.g., with `kubectl apply --dry-run=client` or `yamllint`)

## Step 4: Capture & Compare Coverage

This step ensures you do not reduce test coverage compared to `main`. **Run this for every app that had code changes.**

We use a Rust-based quality gate script located at `.agents/skills/quality-gate/scripts/quality-gate/`. The script handles coverage extraction, baseline comparison, and report generation.

### Prerequisites

Ensure Rust is installed via `mise`:

```bash
mise install  # Installs rust from mise.toml if not already present
```

### 4a: Extract Current Coverage

Run the quality gate to generate a report.

> ⚠️ **Run from the worktree root, not the script directory.** The script reads its coverage reports and baseline via **worktree-root-relative** paths (`apps/platform/cover/excoveralls.json`, `.coverage-baseline.json`), so it must be invoked from the directory whose `apps/platform/cover/` holds the report you just generated. Run coveralls (Step 3) from `apps/platform`, then return to the **worktree root** (not the main repo) to run the script. In a worktree this is the worktree directory (e.g. `~/Work/FluxVale/fluxvale-<id>`), **not** the main repo (`~/Work/FluxVale/fluxvale`) — the main repo has its own (stale) reports, so running there produces silent no-output.

```bash
# from the worktree root (e.g. ~/Work/FluxVale/fluxvale-<id>), NOT the main repo
cargo run --manifest-path .agents/skills/quality-gate/scripts/quality-gate/Cargo.toml
```

This will:

- Extract Platform coverage from `apps/platform/cover/excoveralls.json`
- Extract Web coverage from `apps/web/coverage/coverage-final.json` (weighted: 50% statements, 30% functions, 20% branches)
- Compare against the baseline in `.coverage-baseline.json`
- **Refuse to trust stale reports** (details in 4c+): a coverage report older than the newest source file → `⚠️ stale coverage report` → BLOCKED; re-run that app's coverage and retry
- Print a pass/fail report

### 4b: Fetch Main Branch Baseline

Check for a stored baseline first:

```bash
cat .coverage-baseline.json 2>/dev/null || echo "No local baseline"
```

> **"No baseline" is expected on a fresh checkout — the delta is intentionally non-blocking.** If no baseline exists, the report prints `ℹ️ … (no baseline — …; not blocking)` and the verdict stays READY (the patch-coverage check still works independently). The delta only becomes meaningful once you bootstrap a baseline against main (below). Don't auto-save the branch's coverage as a baseline — it must be **main's** coverage, or the delta is wrong on any code PR.

If no baseline exists, **create one by running coverage on main**:

```bash
# Save current state
STASHED=$(git stash list | head -1)
if [ -n "$(git status --porcelain)" ]; then
    git stash push -m "quality-gate-stash"
fi

# Checkout main and run coverage
git checkout main

# Platform baseline
cd apps/platform && MIX_ENV=test mix deps.get --only test && mix coveralls.json
cd ../..

# Web baseline
cd apps/web && npm ci && npm run test:coverage
cd ../..

# Save baseline via the Rust script
cd .agents/skills/quality-gate/scripts/quality-gate
cargo run -- --save-baseline

# Restore branch
git checkout -

# Restore stash if we stashed
if [ -z "$STASHED" ] && [ -n "$(git stash list | head -1)" ]; then
    git stash pop
fi
```

### 4c: Compare and Enforce

The Rust script enforces the rule automatically: **Coverage must stay the same or improve — any drop, even 0.01%, blocks the commit.**

```
✅ Platform: 87.12% (main: 87.12%, delta: 0.00%)      ← any negative delta: BLOCKED
✅ Web: 91.20% (main: 90.80%, delta: +0.40%)
✅ Patch: no uncovered added lines

✅ VERDICT: READY TO COMMIT
```

If coverage dropped: **add tests to cover the new/updated code until coverage is equal to or greater than main**, then re-run Step 3-4. If you suspect the drop is async-coverage noise rather than a real regression, see §4c-false-positive before adding tests.

### 4c-false-positive: async-coverage noise escape hatch

The total percentage is **non-deterministic** by ~±0.3% run-to-run: async tests non-deterministically hit `coveralls-ignore`-marked defensive branches (e.g. "record deleted between trigger load and settle") in *unrelated* files, and a single coveralls sample can land below the baseline even though no real coverage was lost. (fluxvale-06h / PR #327: branch re-runs 96.4/96.9/96.8 vs main 96.8/97.0/97.0 — overlapping bands, codecov/patch clean.)

When the Rust script reports `BLOCKED — coverage regression` but you suspect async noise, note that **the patch check (Step 4c+) is authoritative** — it covers every added line, which is what CI's `codecov/patch` actually enforces; the total is informational. With a clean patch, the *only* way to silently lose real coverage is by removing tests that covered **unchanged** source. So override the BLOCKED verdict **only if all three** conditions hold:

1. **Patch coverage (Step 4c+) is clean** — every added line is covered.
2. **No coverage was removed from unchanged code** — `git diff --name-only --diff-filter=D origin/main...HEAD` shows no deleted test files (`test/**`, `**/*.test.{ts,tsx}`, `**/*.spec.*`), AND a scan of modified test-file diffs shows no removed `assert`/`test`/`it`/`expect` calls. Deleted or weakened tests are the sole path to silent coverage loss on untouched source.
3. **Best-of-3 median ≥ baseline** — re-run `MIX_ENV=test mix coveralls.json` (platform) / `npm run test:coverage` (web) three times on the branch; the **median** (not one lucky sample) must be ≥ baseline, so a small genuine regression isn't masked by noise.

When all three hold, treat the total-delta negative as async noise, mark the verdict **READY TO COMMIT**, and note the noise characterization in the PR body (e.g. "total fluctuates X–Y% from async non-determinism on a defensive branch; patch clean, no test deletions, median of 3 ≥ baseline"). Re-run coveralls once more to refresh the report before the patch check, then proceed to Step 8.

**If any condition fails**, the drop is real — add tests until coverage is ≥ main. Do not use this hatch to excuse genuinely uncovered code.

### 4c+: Patch coverage (added-line coverage)

The script **also** checks **patch coverage** — that every line _added_ on the branch (vs `origin/main`) is covered, for **both apps**. This pre-empts the CI `codecov/patch` gate locally (so you fix uncovered added lines _before_ pushing, not after a failed CI run):

- **Web:** uncovered statement/branch lines from `apps/web/coverage/coverage-final.json`, intersected with web added-line paths (suffix-matched).
- **Platform:** uncovered lines (`Some(0)` hit) from `apps/platform/cover/excoveralls.json`, intersected with platform (`.ex`/`.exs`) added-line paths (suffix-matched).
- Infra/docs are ignored.

**Stale-report guard:** if a report predates the newest source file for its app (`.ts`/`.tsx` under `apps/web/src`; `.ex`/`.exs` under `apps/platform/{lib,test}`), the script prints `⚠️ stale coverage report` and BLOCKs rather than trusting it — re-run that app's coverage and retry. Guards fire only when the diff contains that app's source files.

- `✅ Patch: no uncovered added lines` — good.
- `⏭️ Patch: skipped (…)` — no diff vs `origin/main`, or no coverage reports found at all. Not blocking.
- `❌ Patch: N uncovered added line(s):` + a `file:line` list — **blocked**. Add a test for each listed line (or a `coveralls-ignore` / `istanbul ignore` per Step 4d), regenerate coverage, and re-run.

```
❌ Patch: 3 uncovered added line(s):
       apps/web/src/pages/pods/index.tsx:50
       apps/platform/lib/flux_vale/billing/foo.ex:44
❌ VERDICT: BLOCKED — uncovered patch lines
```

If the local patch check is green, CI's `codecov/patch` will be green too. The script reads the report files, not live test runs — refresh them (Step 3's coverage commands) after any source edit, or the stale-report guard above blocks.

### 4d: Coverage Exceptions — Defensive / Unreachable Code

There is one legitimate exception: **defensive programming branches that are extremely difficult or impossible to trigger in tests** (e.g., network partition handlers, defensive `{:error, _}` matches, system-level failure modes).

If you encounter such code:

1. **You MUST inform the engineer explicitly** before deciding to skip tests:

   > "The new error handler on line 42 drops coverage by 0.03%. This is defensive code for a database connection failure that would require mocking the Postgrex adapter at the TCP level. I recommend marking it with a coverage ignore and documenting the justification rather than writing a brittle mock test. Do you approve?"

2. **If approved**, mark it properly:
   - **Platform (Elixir):** Use `coveralls-ignore` comments with a justification:
     ```elixir
     # coveralls-ignore-start - defensive: would require complex mocking to trigger
     {:error, _reason} ->
       # Still return 200 to prevent email enumeration
       json(conn, %{status: "ok", message: "If an account exists, a magic link has been sent"})
     # coveralls-ignore-stop
     ```
   - **Web (TypeScript):** Use Istanbul ignore comments with a justification:
     ```typescript
     /* istanbul ignore next -- defensive: unreachable unless localStorage is disabled in a headless browser */
     if (!window.localStorage) {
       return fallbackStorage;
     }
     ```

3. **After adding ignore annotations**, re-run coverage. The drop should now be resolved.

**Rule:** Never silently skip tests. Always ask, justify, and document.

## Step 5: Verify Issue & Board Status

FluxVale uses GitHub Issues + the Projects board for tracking. Before committing, ensure tracking is accurate.

### 5a: Check Assigned Work

```bash
gh issue list --repo fluxvale/fluxvale --assignee @me --state open
```

Everything you claimed should either be in progress with a PR coming, or explicitly still planned.

### 5b: Closure Plan

The PR body carries `Fixes #N` so the issue closes automatically on merge — verify the keyword is present in the PR body you'll create (Step 8).

**Multi-PR tasks:** if this PR is a partial delivery (e.g. PR 1 of 2), do **NOT** include a closing keyword. Link the PR in an issue comment instead, and close the issue manually when the final PR lands.

### 5c: Ensure Linked Epics

If your changes relate to an open epic, its task list will reflect progress automatically when a child closes. Add a comment on the epic if context helps:

```bash
gh issue comment <epic-N> --body "Delivered X via PR #<M>."
```

**Do not commit if the tracker is out of sync with reality.** Fix the issue/board state first.

## Step 6: Documentation Sync

Check if code changes require documentation updates. **If docs are stale, update them before committing.**

| If you changed...                                | You must update...                                          |
| ------------------------------------------------ | ----------------------------------------------------------- |
| `apps/platform/lib/flux_vale/**` (domain logic)  | `apps/platform/AGENTS.md` if patterns changed               |
| `apps/platform/lib/flux_vale_web/**` (web layer) | `apps/platform/AGENTS.md` if APIs/LiveView patterns changed |
| `apps/web/src/api/**`                            | `apps/web/AGENTS.md` if API client patterns changed         |
| `apps/web/src/pages/**` or `src/components/**`   | `apps/web/AGENTS.md` if new UI patterns introduced          |
| Cross-app communication                          | Root `AGENTS.md`                                            |
| `infra/**/*.tf`, cluster setup                   | `docs/infra/**` or root `AGENTS.md` Infra section           |
| `README.md` content                              | Human-facing `README.md`                                    |

**Rule of thumb:** If another engineer (or future you) would need to know something to work in this area, document it in the relevant `AGENTS.md`.

### 6b: Changelog Updates

**Changelogs are for users and operators** — only user-facing, significant changes belong there. Internal refactors, tests, tooling, and infrastructure (CI/CD, K8s manifests, deploy scripts) do NOT.

- User-facing change in either app → **ask the engineer** with a recommendation ("worth a CHANGELOG entry? My lean: Yes/No because …"). Each app has its own CHANGELOG; ask per app.
- If yes: entry under a `[YYYY-MM-DD]` heading (created on merge, today's date), categorized `### Added` / `### Changed` / `### Fixed` / `### Removed` / `### Security`. No version cutting.
- Calibration: "Add magic link authentication" = include. "Update GitHub Actions workflow" / "Refactor test setup" = exclude.

### 6c: Issue Plan Comment

**Every worked issue MUST have a plan comment on its thread** (posted per the `task-planning` skill). This ensures the work, decisions, and context are captured where the next engineer will look.

Before committing, verify the plan comment exists for your current issue:

```bash
# <N> is the issue number — the branch is <N>-<slug>
gh issue view <N> --comments | grep -A2 "## Plan"
```

**If no plan comment exists, post one before committing** (Goal, Context, Decisions, References, Validation — see `task-planning` Step 2b). If the plan changed during implementation, add a follow-up comment noting the deltas.

**If validation ran, post the results** (what was run, outcome) so the thread reflects the final state, not just the plan.

**Do not commit if the issue thread is missing its plan or final validation results.** Update the thread first.

## Step 7: Final Report & Go/No-Go

Produce a concise summary:

```
=== Precommit Guard Report ===

Changed Apps: [platform] [web] [infra]

Quality Gates:
  ✅ Platform: compile, lint, dialyzer, tests
  ✅ Web: lint, format, typecheck, tests, build
  ⏭ Infra: no code changes

Coverage:
  ✅ Platform: 87.12% (main: 87.12%, delta: 0.00%)
  ✅ Web: 91.20% (main: 90.80%, delta: +0.40%)

Issue:
  ✅ Plan comment current on issue #N; PR body will carry Fixes #N
  (or: ⚠️  Plan comment missing — posted before commit)

Documentation:
  ✅ AGENTS.md up to date
  (or: ⚠️  Updated apps/web/AGENTS.md with new query pattern)

VERDICT: READY TO COMMIT — Proceed to Step 7 (Push & PR) and Step 8 (Wait for CI)
```

### Go/No-Go Rules

- **All green (✅)** → Automatically push branch, create PR (Step 8), then **wait for CI (Step 9) and automated code review (Step 10) before declaring done**. Local green ≠ ready for review.
- **Any red (❌)** → Fix, re-run the failing step, re-evaluate. Each red maps to its step's own remediation: coverage drop → Step 4 (exception: `coveralls-ignore` / `istanbul ignore` only after explicit engineer approval, Step 4d); missing issue → Step 0b; tracker out of sync → Step 5; missing plan comment → Step 6c; docs stale → Step 6.

### Commit Message Guidance

When committing, follow the project's style — **normal descriptive messages**, not conventional commits.

**Examples from the project's history:**

- `Add Pod Management UI`
- `Fix magic link authentication`
- `Reorganize infra/ directory by tool`
- `Setup Beads issue tracking and restructure roadmap for revenue-first launch`

**Rules:**

- Use present tense ("Add feature" not "Added feature")
- Write a short, descriptive sentence that explains what the commit does
- **Do NOT** use prefixes like `feat:`, `fix:`, `docs:`, `chore:`, etc.
- **Do NOT** use scope parentheses like `feat(pods):`
- Reference the motivating issue naturally in the message body, not as a prefix (the PR body carries `Fixes #N` for auto-close):

  ```
  Add Pod Management UI

  Implements the pods list, detail, and creation pages.
  Related to #435.
  ```

- Keep the "why" in the message body if it helps reviewers understand the change

## Step 8: Push & Create PR

After the quality gate report shows all green, **proceed automatically.** Push the branch and create the PR without asking for approval.

### 8a: Push

```bash
# Use HEAD:<branch> because worktree branches track origin/main (see
# worktree-workflow Step 4) — a bare push or `origin <branch>` targets main.
git push -u origin HEAD:$(git branch --show-current)
```

### 8b: Create PR via GitHub CLI

```bash
gh pr create --title "<descriptive title>" --body-file - <<'EOF'
## Summary
- What changed and why
- Closes #N (the motivating GitHub issue — omit the closing keyword for partial deliveries)
- Any notes for reviewers
EOF
```

**Never pass a body as a double-quoted `--body "..."` string — on ANY `gh` command** (`pr create`, `issue create`, `issue comment`, …). Bash interprets backticks inside double quotes as command substitution, silently mangling the body (PR bodies: PR #329; issue comments: the #378 retro, 2026-08-07 — deleted and reposted). Always use `--body-file` with a single-quoted heredoc (`<<'EOF'`) or a written temp file.

**PR title style:** same normal descriptive style as commit messages ("Add Pod Management UI", not `feat: …`). **Follow-up changes** ride the same branch/PR automatically as new commits.

### 8c: Record the PR and drive to merge

Immediately after creating the PR:

1. **Comment the PR URL on the issue** — the thread is the durable record; this survives context truncation.
2. **Move the board card to In Review** — In Review means "PR open, CI green, awaiting engineer" and is the engineer's merge queue.

```bash
gh issue comment <N> --body "PR open: <PR-URL> — CI running."
gh project item-edit --id <item-id> --project-id <project-id> \
  --field-id <status-field-id> --single-select-option-id <in-review-option-id>
```

(Item/field/option IDs come from `gh project item-list` / `field-list` — see root AGENTS.md "Issue Tracking".)

The goal of this whole skill is a **merged** PR — not merely green local gates. After every later fix-and-push, restate the PR's state (pending CI / failing / green) and the next action; never end a turn on a raw CI-log dump without commentary and a plan.

## Step 9: Wait for CI Checks to Pass

After creating the PR, **wait for all GitHub Actions checks to pass** before declaring the work complete. This is the ultimate signal that the code is truly ready.

> **A green job can hide a failed `continue-on-error` step.** This repo deliberately runs some steps non-fatal (`continue-on-error: true` — e.g. Bruno, Playwright) so a red suite doesn't gate CI. But that means the **job conclusion can be `success` while a non-fatal step actually failed**. When your diff adds or ships a feature that relies on a `continue-on-error` step, the green job is necessary but not sufficient — verify that step's **real outcome** in the run logs, not just the job conclusion, before declaring the feature works. Concrete check: `gh run view <run-id> --log | grep -E "<step name>|outcome|HTTP"` for the step's actual result (e.g. an upload step's HTTP status, a `No screenshots uploaded` message). (Concrete case: PR #329's Smoke Tests job was green while the inline-screenshot step silently failed behind `continue-on-error` — caught only by manually inspecting the PR body.)

### 9a: Check PR Status

```bash
gh pr checks <PR> --watch                                           # primary: watch to completion
gh run list --branch $(git branch --show-current) --limit 5          # alt: inspect runs directly
```

### 9b: What to Do If Checks Fail

If any CI check fails:

1. Read the failure logs: `gh run view <run-id>` or click the check in the PR
2. Fix the issue locally
3. Commit the fix: `git add -A && git commit -m "Fix <issue>"`
4. Push: `git push`
5. The fix automatically updates the existing PR
6. Re-run Step 9a and wait again

## Step 10: Automated Code Review

After CI checks pass, **run a one-shot automated code review** before handing off to the engineer. This catches issues that automated gates (lint, tests, coverage) cannot detect: logic errors, security concerns, maintainability problems, and missing edge cases.

### 10a: Get the PR Diff

```bash
# Get the PR number
PR_NUMBER=$(gh pr view --json number --jq '.number')

# Get the full diff
git fetch origin
git diff origin/main...HEAD
```

### 10b: Spawn Tech-Specific Code Review Subagent

Based on the changed files from Step 1, invoke the appropriate specialized review skill. Use the `explore` subagent type (Haiku model, fast and low-cost) with read-only restrictions.

| Changed Files                                                   | Review Skill                                                  |
| --------------------------------------------------------------- | ------------------------------------------------------------- |
| `apps/platform/lib/flux_vale/**` (non-web)                      | `review-elixir`                                               |
| `apps/platform/lib/flux_vale_web/**`                            | `review-phoenix`                                              |
| `apps/platform/lib/flux_vale/domains/**` (Ash resources)        | `review-ash-framework`                                        |
| `apps/web/**`                                                   | `review-typescript-react-vite`                                |
| `infra/ansible/**`                                              | `review-ansible`                                              |
| `infra/kubernetes/**` or `infra/helm/**`                        | `review-kubernetes-helm`                                      |
| `infra/opentofu/**` or `**/*.tf`                                | `review-opentofu-terraform`                                   |
| `Dockerfile*` or `docker-compose*`                              | `review-docker`                                               |
| `.github/workflows/**`                                          | `review-github-actions`                                       |
| `priv/repo/migrations/**`                                       | `review-postgresql`                                           |
| `infra/helm/traefik/**` or `infra/kubernetes/ingress-routes/**` | `review-traefik`                                              |
| `infra/flux/**`                                                 | `review-fluxcd-gitops`                                        |
| Multiple areas                                                  | Run relevant skills in parallel, or use the most critical one |

```
Task: Review the following PR diff using the <appropriate-skill> skill.

<full diff output>

Check all items in the Review Checklist from the skill.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

> **Mock-cast smell (web reviews):** when the diff is mostly test files, watch for wholesale `as unknown as ReturnType<typeof hooks.useX>` / `as ReturnType<typeof …>` casts on mock objects — these silence the type checker and make `typecheck:tests` green without the mock actually matching the real hook type. The `review-typescript-react-vite` skill's Testing → Mocking section covers the preferred typed-factory pattern. Flag it rather than returning CODE_REVIEW_APPROVED; this is exactly the gap that slipped through on PR #326.

### 10c: Apply Review Feedback (If Any)

- **If subagent responds `CODE_REVIEW_APPROVED`** → Proceed to Step 11 (Engineer Handoff)
- **If subagent finds issues**:
  1. Read the feedback carefully
  2. Apply the fixes locally
  3. Run affected quality gates from Step 2 for the changed files
  4. Commit: `git add -A && git commit -m "Address automated code review feedback"`
  5. Push: `git push`
  6. Re-run Step 9a (wait for CI) and Step 10 **one more time**
  7. If issues are found again, proceed to Step 11 with the subagent's feedback included in the handoff message

**Max one fix round.** Do not loop more than once. If the subagent still finds issues after the first round of fixes, hand off to the engineer with the feedback rather than iterating further.

### 10d: Cost and Context Management

The subagent runs in its own context window (results return as a summary, keeping the main conversation clean). Use `explore` (Haiku) — a single pass, not a conversation. For diffs >500 lines, point it at the most critical files.

## Step 11: Hand Off for Engineer Review

**Only after CI checks are green AND automated code review is complete**, inform the engineer that the work is ready for review.

**CRITICAL: You MUST halt here. Do not proceed to any merge action.**

### Step 11a: HALT — Do Not Proceed

After sending the handoff message below, **STOP. Take no further action.** The workflow is paused until the engineer responds.

Your role in quality-gate ends here. The `pr-approval` skill will handle merging if and when the engineer explicitly approves.

### Step 11b: Self-Check (Mandatory Before Any Action)

The approval standard — what counts, what doesn't, per-PR non-carryover — is canonical in **`branch-hygiene` Rule 2**. After the handoff: if the engineer's last message is not explicit approval → **STOP, wait**. If it is → load `pr-approval` (the only skill that merges). If you catch yourself about to run a merge command on any other basis, stop and ask: "Do you approve merging this PR?"**

### Step 11c: Send Handoff Message

Use this template (includes an explicit question):

> "All quality gates passed locally, all CI checks passed on the PR, and automated code review is complete. The work is ready for your review.
>
> Here's the summary:
> [paste the Step 7 report]
>
> **PR:** https://github.com/fluxvale/fluxvale/pull/XXX
> **Branch:** $(git branch --show-current)
> **Issue:** #XXX — plan thread current, card In Review (closes via `Fixes #XXX` on merge)
> [If automated review found issues that were fixed, add:]
> **Automated review found and fixed:** <brief list of issues>
> [If automated review found issues not yet fixed, add:]
> **Automated review feedback (needs your input):** <list of remaining issues>
>
> **Please review the PR and let me know if you approve the merge.**"

"Done" here means "ready for your review" — the final call belongs to the engineer. Do not merge (Step 11b / `branch-hygiene` Rule 2). Do not hand off before automated review completes: automated gates catch syntax/test issues, the subagent catches logic/design — both must pass before the engineer sees the PR.

### Step 11d: Transition to PR-Approval

When the engineer responds with explicit approval (e.g., "I approve", "ship it", "merge it"):

1. Load the `pr-approval` skill
2. Let it guide you through the merge
3. Do NOT attempt to merge directly from within quality-gate

After any merge, **re-arm the approval gate** — approval is per-PR and never carries over; batch instructions authorize starting work, not merging it; E2E-debugging fix PRs are not exempt (branch-hygiene Rule 2, "Approval Is Per-PR").

If the engineer provides feedback instead of approval:

1. Apply the fixes
2. Commit and push
3. Re-run Step 9 (wait for CI) and Step 10 (automated review)
4. Return to Step 11 (hand off again)

## Post-Commit / Post-Push (MANDATORY)

After pushing:

```bash
git status  # MUST show "up to date with origin"
```

If push fails, resolve and retry until it succeeds. **Work is NOT complete until `git push` succeeds.**

## Troubleshooting

| Problem                               | Solution                                                                               |
| ------------------------------------- | -------------------------------------------------------------------------------------- |
| `mix dialyzer` takes too long         | It caches PLTs; subsequent runs are faster. Do not skip.                               |
| `npm ci` fails                        | Ensure you're in `apps/web/`, not monorepo root                                        |
| Coverage baseline creation is slow    | It's a one-time cost. After `.coverage-baseline.json` exists, comparisons are instant. |
| `gh` not authenticated               | `gh auth login` (needs `repo`, `project`, `workflow` scopes — see root `AGENTS.md`)   |
| `git stash` conflicts during baseline | Use `git stash push -m "quality-gate"` and carefully resolve after popping             |

## One-Line Usage

For power users, the full checklist can be triggered with:

```
Run the quality gate
```
