---
name: quality-gate
description: Enforces beads task tracking, branch safety, quality gates, coverage checks, beads updates, automated code review, and documentation sync before git commit/push in the FluxVale monorepo. Automatically pushes branch and creates PR when all gates pass.
when_to_use: Activate when the user asks to commit, push, create a PR, make a PR, or finish work, or at the end of any session with code changes.
---

# Quality Gate

This skill guides you through a complete quality gate checklist for the FluxVale monorepo. **Never commit or push without running this checklist first.**

## When to Use

Activate this skill whenever:

- The user asks to commit, push, "make the PR", "create a PR", "open a PR", or "finish up"
- The user says "I'm done", "wrap up", "let's ship this", or "PR is ready"
- Before any `git commit`, `git add`, `git push`, `gh pr create`, or PR-related operation
- At the end of any work session that involved code changes
- When the user asks "are we ready to commit?", "are we ready to push?", or "are we ready for PR?"

**Proactive loading:** If you are about to perform any git mutation (commit, push, PR creation) and this skill has not loaded, load it yourself. Do not wait for the user to say the exact trigger words.

## Quick Decision Tree

```
Are you on main?
├── Yes → Create a feature branch in a worktree (Step 0), then continue
│         (the quality-gate Rust script also enforces this — it exits non-zero if on main)
└── No  → Continue

What kind of changes are these?
├── Code changes (Elixir lib/, TypeScript src/, infra, etc.)
│   ├── Need a beads issue? (Step 0b)
│   │   ├── Yes → Use it as the branch name (Step 0c)
│   │   └── No  → Create and claim one NOW (Step 0b)
│   └── Run full checklist (Steps 1-7)
│   └── All green? → Commit, push, create PR (Step 8), wait for CI (Step 9), automated review (Step 10), handoff (Step 11)
│       └── Any red?   → Fix first, then retry
│
├── CI / infra / utility changes (.github/workflows/**, priv/scripts/**, Dockerfile*, Makefile, etc.)
│   │   These trigger app paths-filter gates in CI but don't affect compiled/tested lib/ or src/ code.
│   ├── Need a beads issue? (Step 0b)
│   └── Run compile + format only (no dialyzer, no coverage, no Postgres needed)
│       └── Verify: `mix compile --warnings-as-errors` + `mix format --check-formatted` (platform)
│           or `npm run typecheck` + `npm run lint` (web) — whichever app's paths-filter is triggered
│       └── Green? → Commit, push, create PR (Step 8), wait for CI (Step 9), handoff (Step 11)
│
├── Documentation / skill files only (AGENTS.md, README, `*.md`, `.agents/skills/**`, `docs/**`)
│   ├── Need a beads issue?
│   │   ├── Yes → Use it as the branch name (Step 0c)
│   │   └── No  → Create one or use pm/ branch (Step 0c)
│   └── Run Step 5 + Step 6 only
│       └── Green? → Commit, push, create PR (Step 8), wait for CI (Step 9), automated review (Step 10), handoff (Step 11)

```

## Step 0: Branch Safety Check

**Never commit directly to `main`.** All work must happen on a feature branch, in a worktree (see the `worktree-workflow` skill). The main working copy should stay at `origin/main` and never carry task changes.

### 0a: Check Current Branch

```bash
git branch --show-current
```

- **If on `main`:** A worktree should have been created at task start (see `task-planning` Step 0b). If you find yourself on `main` with uncommitted task work, move it into a worktree now:

  ```bash
  git worktree add ../fluxvale-<id> -b <id>-<short-description> origin/main
  cd ../fluxvale-<id>
  ```

- **If on a feature branch inside the main working copy (not a worktree):** Allowed only for a truly trivial one-line edit. For real work, prefer a worktree so another agent can work in parallel. Load the `branch-hygiene` skill for the naming rules that still apply.
- **Never create a branch from another feature branch** — always branch off `origin/main`.

### 0b: Beads Task Requirement — All Work Must Be Tracked

**Every unit of work MUST have a corresponding beads issue.** No exceptions.

Before creating a branch, verify you have a beads issue:

```bash
bd ready          # See available work
bd show <id>      # View issue details
```

If you already claimed an issue for this work, use its ID as the branch name.

If there is **no beads issue** for the current work:

1. **Create one immediately:**

   ```bash
   bd create --title "<short description>" --priority <P0|P1|P2>
   ```

2. **Claim it:**

   ```bash
   bd update <new-id> --claim
   ```

3. **Then proceed to create the branch.**

**Do not write a single line of code until the work is tracked in beads.** This rule exists so that:

- Work history is searchable and auditable
- Context is preserved for future engineers
- The roadmap reflects reality
- Pull requests can reference the issue that motivated them

### 0c: Branch Naming

**Use the beads issue ID plus a short description as the branch name.** Branches are created with `git worktree add` (see Step 0a / `worktree-workflow`); the naming rules below still apply.

Drop the `fluxvale-` prefix (it's redundant — this is the FluxVale repo). Use the numeric ID followed by a short kebab-case description:

```bash
git worktree add ../fluxvale-435 -b 435-add-quality-gate-agent-skill origin/main
git worktree add ../fluxvale-22 -b 22-pod-management-ui origin/main
git worktree add ../fluxvale-14 -b 14-fix-magic-link-auth origin/main
```

This makes branches readable in `git branch` listings while still tracing directly back to the beads issue.

**Never** use the full `fluxvale-` prefix in branch names.

### Code Branch Naming

For code work with a beads issue, prefer the `<id>-<description>` format above. You may also use conventional prefixes for the type of change:

```bash
git worktree add ../fluxvale-435 -b feat/435-add-quality-gate-agent-skill origin/main
git worktree add ../fluxvale-14 -b fix/14-magic-link-auth origin/main
git worktree add ../fluxvale-deps -b chore/update-dependencies origin/main
```

Allowed prefixes for code branches: `feat/`, `fix/`, `chore/`, `docs/`, `refactor/`, `test/`, `infra/`

### PM-Only Branch Naming

For **project management work** (reorganizing task docs, updating roadmaps, restructuring epics — no code changes), use the `pm/` prefix with a descriptive kebab-case name:

```bash
git worktree add ../fluxvale-pm-m71 -b pm/restructure-server-provisioning-epic origin/main
git worktree add ../fluxvale-pm-supersede -b pm/close-superseded-issues-k7d-v5n origin/main
git worktree add ../fluxvale-pm-deps -b pm/update-m71-dependencies origin/main
```

This makes PM branches immediately recognizable in `git branch` listings and groups them together.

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

If the merge-base is behind `origin/main`, rebase before running quality gates (otherwise the diff and coverage comparison are against a stale main):

```bash
git stash push -u -m "quality-gate-stash"
git reset --hard origin/main
git stash pop
# If conflicts: resolve, then recompile/retest before proceeding
```

For worktrees created off `origin/main` (the normal case), `git reset --hard origin/main` is safe because the worktree has no commits of its own — only uncommitted working-tree changes.

### 0e: Verify PR/Branch State From Tooling, Never Memory

**Never assert the existence or absence of a PR or branch from memory.** Long sessions lose earlier turns. Before claiming "we haven't opened a PR" / "let's start the PR" / "is there already a branch?", verify first and trust the tooling:

```bash
gh pr list --state all --head $(git branch --show-current)   # or: --author @me
git worktree list                                            # active worktrees
git branch -a                                                # all branches
```

If a PR already exists for this branch, **use it** (push follow-up commits to it) — do not open a duplicate. Record the PR # into the beads task doc's `Completion` block the moment a PR is created, so the state is durable across context truncation.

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
| `.beads/**`                                       | Beads metadata            |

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
- **Refuse to trust a stale platform report** — if `excoveralls.json` predates the newest `.ex`/`.exs` under `apps/platform/{lib,test}` (e.g. you forgot to re-run coveralls after editing source, or a chained `mix format && coveralls` short-circuited), the patch check reports `⚠️ stale coverage report` and the verdict is BLOCKED. Re-run `MIX_ENV=test mix coveralls.json` from `apps/platform` and retry. The same guard applies to the **web** report: if `coverage-final.json` predates the newest `.ts`/`.tsx` under `apps/web/src`, re-run `npm run test:coverage` from `apps/web`. Both guards only trigger when the diff contains source files for that app.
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

Example output:

```
✅ Platform: 87.12% (main: 87.12%, delta: 0.00%)
✅ Web: 91.20% (main: 90.80%, delta: +0.40%)
✅ Patch: no uncovered added lines

✅ VERDICT: READY TO COMMIT
```

Example failure:

```
❌ Platform: 85.64% (main: 87.12%, delta: -1.48%)
✅ Web: 91.20% (main: 90.80%, delta: +0.40%)

❌ VERDICT: BLOCKED — coverage regression (platform)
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

- **Web:** uncovered statement/branch lines from `apps/web/coverage/coverage-final.json`, intersected with web added-line paths (matched as suffixes). If the web report predates the newest `.ts`/`.tsx` under `apps/web/src`, the script refuses to trust it (`⚠️ stale coverage report` → BLOCKED) — re-run `npm run test:coverage` from `apps/web` and retry.
- **Platform:** uncovered lines (`Some(0)` hit) from `apps/platform/cover/excoveralls.json`, intersected with platform (`.ex`/`.exs`) added-line paths (matched as suffixes). If the platform report predates the newest source file under `apps/platform/{lib,test}`, the script refuses to trust it (`⚠️ stale coverage report` → BLOCKED) — re-run coveralls and retry.

Infra/docs are ignored.

- `✅ Patch: no uncovered added lines` — good.
- `⏭️ Patch: skipped (…)` — no diff vs `origin/main`, or no coverage reports found at all. Not blocking.
- `❌ Patch: N uncovered added line(s):` + a `file:line` list — **blocked**. Add a test for each listed line (or a `coveralls-ignore` / `istanbul ignore` per Step 4d), regenerate coverage, and re-run.

```
❌ Patch: 3 uncovered added line(s):
       apps/web/src/pages/pods/index.tsx:50
       apps/platform/lib/flux_vale/billing/foo.ex:44
❌ VERDICT: BLOCKED — uncovered patch lines
```

If the local patch check is green, CI's `codecov/patch` will be green too. **Refresh both coverage reports before running the script** — it reads those files, not live test runs:

```bash
# web (from apps/web)
npm run test:coverage
# platform (from apps/platform) — required whenever platform lib/test changed
MIX_ENV=test mix coveralls.json
```

The platform patch check is only meaningful when `excoveralls.json` is fresh; if it isn't, the script blocks on a stale report rather than printing a false "Patch: clean".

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

## Step 5: Verify Beads Status

FluxVale uses `bd` (beads) for issue tracking. Before committing, ensure work tracking is accurate.

### 5a: Check Claimed Work

```bash
bd ready
```

Look for issues with `◐ in_progress` status claimed by you.

### 5b: Update Completed Work

If you finished a task:

```bash
# If the issue is complete
bd close <issue-id>

# If partially done, update status
bd update <issue-id> --status <status>
```

**Multi-PR tasks:** if this PR is a partial delivery (e.g. PR 1 of 2), do **not** `bd close`. Keep the issue `in_progress`, update the task doc's `Completion` block with the merged PR #, and list the remaining PR(s). Only close when the final PR lands.

### 5c: Ensure Linked Epics/Tasks

If your changes relate to an open epic or task, verify the parent issue reflects progress. Add a comment if needed:

```bash
bd comment <issue-id> "Implemented X in commit <sha>"
```

**Do not commit if beads is out of sync with reality.** Close or update issues first.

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

**Changelogs are for users and operators.** They answer "what changed and why?" Only user-facing, significant changes belong in the changelog. Infrastructure changes (CI/CD, K8s manifests, deploy scripts) do NOT.

**Rules:**

| If you changed...                              | Changelog needed? | Notes                           |
| ---------------------------------------------- | ----------------- | ------------------------------- |
| `apps/platform/**` (user-facing code)          | Ask engineer      | Offer your recommendation       |
| `apps/web/**` (user-facing code)               | Ask engineer      | Offer your recommendation       |
| `apps/**` (internal refactor, tests, tooling)  | No                | Unless it affects user behavior |
| Infrastructure (`infra/`, `.github/workflows`) | No                | Users don't care                |
| Both apps                                      | Ask per app       | Each app has its own CHANGELOG  |

**Process:**

1. **Before committing, evaluate the changes:**
   - Does this change user-facing behavior (UI, API, auth flow, features)?
   - Is it significant enough that users or operators would want to know?
   - Would you mention it in a "what's new" update?

2. **If unsure, ask the engineer:**
   - "This PR changes [X]. Do you think this is worth adding to the CHANGELOG?"
   - Offer your recommendation: "My recommendation: [Yes/No] because [reason]"

3. **If yes, add under the current date section `[YYYY-MM-DD]`:**
   - New features under `### Added`
   - Behavioral changes under `### Changed`
   - Bug fixes under `### Fixed`
   - Removed features under `### Removed`
   - Security fixes under `### Security`

4. **Date sections are created on merge:**
   - When a PR is merged, add the entry under `[YYYY-MM-DD]` using today's date
   - If the section doesn't exist yet, create it
   - No "cutting" or version releases needed

**Examples of what to include:**

- "Add magic link authentication flow"
- "Fix dashboard loading state on slow connections"
- "Change API response format for user profiles"

**Examples of what to exclude:**

- "Update GitHub Actions workflow"
- "Refactor test setup"
- "Fix yq syntax in deploy script"
- "Add Kubernetes ConfigMap for feature flags"

### 6c: Beads Task Documentation

**Every beads issue MUST have a corresponding document in `docs/beads/`.** This ensures the work, decisions, and context are captured alongside the code.

Before committing, verify the doc exists for your current beads issue:

```bash
# Check for a doc matching the current branch (beads issue ID)
ls docs/beads/$(git branch --show-current).md 2>/dev/null || \
  ls docs/beads/*/$(git branch --show-current).md 2>/dev/null || \
  echo "No beads task doc found"
```

**If no doc exists, create one before committing.** The doc should live at:

- `docs/beads/fluxvale-xxx.md` — for standalone tasks (no epic)
- `docs/beads/fluxvale-epic/fluxvale-xxx.md` — for tasks within an epic

**Minimum content for a new beads task doc:**

- **Goal** — What this task achieves in one sentence
- **Context** — Why this task exists, what problem it solves
- **Decisions** — Any architectural or design decisions made during implementation
- **Reference** — Links to relevant code, PRs, or other docs

**If a doc exists but is incomplete or stale, update it.** The doc should reflect the final state of the implementation, not just the plan.

**Do not commit if the beads task doc is missing or stale.** Create or update it first.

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

Beads:
  ✅ No claimed in-progress issues
  (or: ⚠️  Issue fluxvale-123 still in_progress — closed it)

Documentation:
  ✅ AGENTS.md up to date
  ✅ Beads task doc exists and is current: docs/beads/fluxvale-435.md
  (or: ⚠️  Updated apps/web/AGENTS.md with new query pattern)
  (or: ⚠️  Created docs/beads/fluxvale-435.md)

VERDICT: READY TO COMMIT — Proceed to Step 7 (Push & PR) and Step 8 (Wait for CI)
```

### Go/No-Go Rules

- **All green (✅)** → Automatically push branch, create PR (Step 8), then **wait for CI checks to pass (Step 9) and automated code review to complete (Step 10) before declaring done**. Local gates passing does NOT mean the work is ready for review.
- **Any red (❌)** → Fix the issue, re-run the failing steps, then re-evaluate
- **Coverage dropped > 0%** → Add tests until coverage is equal to or exceeds main
  - _Exception:_ Defensive/unreachable code may be skipped with `coveralls-ignore` / `istanbul ignore` **only after explicit engineer approval** (see Step 3d)
- **Missing beads task** → Create and claim a beads issue before proceeding (Step 0b)
- **Beads out of sync** → Update beads first
- **Missing beads task doc** → Create or update `docs/beads/<issue-id>.md` before committing (Step 6c)
- **Docs stale** → Update docs first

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
- If a beads issue is relevant, reference it naturally in the message body, not as a prefix:

  ```
  Add Pod Management UI

  Implements the pods list, detail, and creation pages.
  Related to fluxvale-435.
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
- Link to related beads issue if applicable: fluxvale-XXX
- Any notes for reviewers
EOF
```

**Never pass the body as a double-quoted `--body "..."` string** — bash interprets backticks in the body as command substitution, silently stripping content like `` `readinessProbe` `` and producing error noise. The heredoc with a single-quoted delimiter (`<<'EOF'`) prevents all bash expansion.

**PR title style:** Use the same normal descriptive style as commit messages:

```
gh pr create --title "Add Pod Management UI" --body-file - <<'EOF'
...
EOF
gh pr create --title "Fix magic link authentication" --body-file - <<'EOF'
...
EOF
```

**Any follow-up changes** can be added as new commits on the same branch and will be reflected in the same PR automatically.

### 8c: Record the PR and drive to merge

Immediately after creating the PR, **finalize and mark Closed** the beads task doc's `Completion` block — the PR number is now known, so write it as `Status: Closed`, `Merged via: PR #N`, plus a one-line outcome. This is the **final commit before the initial CI run / handoff** — that commit rides the normal pre-approval CI (which is running anyway), so `pr-approval` later needs **no post-approval doc push** (a post-approval push re-triggers CI and blocks the immediate merge — the fluxvale-422 friction). Marking `Closed` pre-merge is mildly presumptuous, but the PR# is known and merge is the expected outcome; if the PR is rejected or changed, correct the doc then. The goal of this whole skill is a **merged** PR — not merely green local gates. After every later fix-and-push, restate the PR's state (pending CI / failing / green) and the next action; never end a turn on a raw CI-log dump without commentary and a plan.

## Step 9: Wait for CI Checks to Pass

After creating the PR, **wait for all GitHub Actions checks to pass** before declaring the work complete. This is the ultimate signal that the code is truly ready.

> **A green job can hide a failed `continue-on-error` step.** This repo deliberately runs some steps non-fatal (`continue-on-error: true` — e.g. Bruno, Playwright) so a red suite doesn't gate CI. But that means the **job conclusion can be `success` while a non-fatal step actually failed**. When your diff adds or ships a feature that relies on a `continue-on-error` step, the green job is necessary but not sufficient — verify that step's **real outcome** in the run logs, not just the job conclusion, before declaring the feature works. Concrete check: `gh run view <run-id> --log | grep -E "<step name>|outcome|HTTP"` for the step's actual result (e.g. an upload step's HTTP status, a `No screenshots uploaded` message). (Concrete case: PR #329's Smoke Tests job was green while the inline-screenshot step silently failed behind `continue-on-error` — caught only by manually inspecting the PR body.)

### 9a: Check PR Status

Use the GitHub CLI to poll for check status:

```bash
# Get the PR number first
PR_NUMBER=$(gh pr view --json number --jq '.number')

# Watch checks until they complete
gh pr checks $PR_NUMBER --watch
```

Or check workflow runs directly:

```bash
# List runs for this branch
gh run list --branch $(git branch --show-current) --limit 5

# Watch the most recent run
gh run watch $(gh run list --branch $(git branch --show-current) --limit 1 --json databaseId --jq '.[0].databaseId')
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

- The subagent runs in its own context window — the review results return as a summary, keeping the main conversation clean
- Use `explore` (Haiku) to minimize cost; the review is a single pass, not a conversation
- If the PR diff is very large (>500 lines), ask the subagent to focus on the most critical files rather than every line

## Step 11: Hand Off for Engineer Review

**Only after CI checks are green AND automated code review is complete**, inform the engineer that the work is ready for review.

**CRITICAL: You MUST halt here. Do not proceed to any merge action.**

### Step 11a: HALT — Do Not Proceed

After sending the handoff message below, **STOP. Take no further action.** The workflow is paused until the engineer responds.

Your role in quality-gate ends here. The `pr-approval` skill will handle merging if and when the engineer explicitly approves.

### Step 11b: Self-Check (Mandatory Before Any Action)

Before typing any command or message after the handoff, ask yourself:

- Did the engineer say "approve", "ship it", "merge it", or "I'm happy with this" in their LAST message?
- If NO → **STOP. Do not merge. Wait for a response.**
- If YES → Load the `pr-approval` skill and let it handle the merge.

**If you catch yourself about to run `gh pr merge` or any merge command without the engineer explicitly approving in their most recent message, STOP immediately and ask: "Do you approve merging this PR?"**

### Step 11c: Send Handoff Message

Use this template (includes an explicit question):

> "All quality gates passed locally, all CI checks passed on the PR, and automated code review is complete. The work is ready for your review.
>
> Here's the summary:
> [paste the Step 7 report]
>
> **PR:** https://github.com/fluxvale/fluxvale/pull/XXX
> **Branch:** $(git branch --show-current)
> **Beads:** fluxvale-XXX (closed)
> [If automated review found issues that were fixed, add:]
> **Automated review found and fixed:** <brief list of issues>
> [If automated review found issues not yet fixed, add:]
> **Automated review feedback (needs your input):** <list of remaining issues>
>
> **Please review the PR and let me know if you approve the merge.**"

**The engineer will review the code and explicitly tell you when the task is accomplished.** "Done" in this context means "ready for your review" — the final call on whether the work is complete belongs to the engineer.

**Do not merge the PR yourself.** Wait for the engineer to give explicit approval, then load the `pr-approval` skill to handle the merge. See the `branch-hygiene` skill for the merge approval policy.

**Do not hand off until automated code review is complete.** Automated gates catch syntax and test issues; the subagent review catches logic and design issues. Both must pass before the engineer sees the PR.

### Step 11d: Transition to PR-Approval

When the engineer responds with explicit approval (e.g., "I approve", "ship it", "merge it"):

1. Load the `pr-approval` skill
2. Let it guide you through the merge
3. Do NOT attempt to merge directly from within quality-gate

**After any merge, re-arm the approval gate.** If the user said "do all of these one by one" or "continue to the next," that authorizes _starting_ the next task — NOT merging it. Each subsequent PR needs its own explicit "merge it" / "approve" before loading `pr-approval`. Do not carry approval from one PR to the next.

**This applies even during E2E debugging loops.** If you discover a bug during live-server-testing and push a fix PR, you MUST still get explicit merge approval before merging — even if the fix is blocking the validation, even if it's a one-line change, and even if CI is green. See the `live-server-testing` skill's "Code Fixes Discovered During Validation" section. Permission to test on a live server does NOT extend to merging code changes.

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
| Can't find `bd` command               | Run `bd bootstrap` first (see root `AGENTS.md`)                                        |
| `git stash` conflicts during baseline | Use `git stash push -m "quality-gate"` and carefully resolve after popping             |

## One-Line Usage

For power users, the full checklist can be triggered with:

```
Run the quality gate
```
