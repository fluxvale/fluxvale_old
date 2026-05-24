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
├── Yes → Create feature branch (Step 0), then continue
└── No  → Continue

What kind of changes are these?
├── Code changes (Elixir, TypeScript, infra, etc.)
│   ├── Need a beads issue? (Step 0b)
│   │   ├── Yes → Use it as the branch name (Step 0c)
│   │   └── No  → Create and claim one NOW (Step 0b)
│   └── Run full checklist (Steps 1-6)
│   └── All green? → Commit, push, create PR (Step 7), wait for CI (Step 8), automated review (Step 9), handoff (Step 10)
│       └── Any red?   → Fix first, then retry
│
├── Documentation only (AGENTS.md, README, human docs)
│   ├── Need a beads issue?
│   │   ├── Yes → Use it as the branch name (Step 0c)
│   │   └── No  → Create one or use pm/ branch (Step 0c)
│   └── Run Step 4 + Step 5 only
│       └── Green? → Commit, push, create PR (Step 7), wait for CI (Step 8), automated review (Step 9), handoff (Step 10)
│
```

## Step 0: Branch Safety Check

**Never commit directly to `main`.** All work must happen on a feature branch.

### 0a: Check Current Branch
```bash
git branch --show-current
```

- **If on `main`:** Create a feature branch immediately:
  ```bash
  git checkout -b <branch-name>
  ```

- **If NOT on `main`:** Load the `branch-hygiene` skill and switch to `main` first. **Never create a branch from a feature branch.**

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

**Use the beads issue ID plus a short description as the branch name.**

Drop the `fluxvale-` prefix (it's redundant — this is the FluxVale repo). Use the numeric ID followed by a short kebab-case description:

```bash
git checkout -b 435-add-quality-gate-agent-skill
git checkout -b 22-pod-management-ui
git checkout -b 14-fix-magic-link-auth
```

This makes branches readable in `git branch` listings while still tracing directly back to the beads issue.

**Never** use the full `fluxvale-` prefix in branch names.

### Code Branch Naming

For code work with a beads issue, prefer the `<id>-<description>` format above. You may also use conventional prefixes for the type of change:

```bash
git checkout -b feat/435-add-quality-gate-agent-skill
git checkout -b fix/14-magic-link-auth
git checkout -b chore/update-dependencies
```

Allowed prefixes for code branches: `feat/`, `fix/`, `chore/`, `docs/`, `refactor/`, `test/`, `infra/`

### PM-Only Branch Naming

For **project management work** (reorganizing task docs, updating roadmaps, restructuring epics — no code changes), use the `pm/` prefix with a descriptive kebab-case name:

```bash
git checkout -b pm/restructure-server-provisioning-epic
git checkout -b pm/close-superseded-issues-k7d-v5n
git checkout -b pm/update-m71-dependencies
```

This makes PM branches immediately recognizable in `git branch` listings and groups them together.

### 0d: Verify Branch is Up to Date
```bash
git fetch origin
git status
```

If the branch is behind `origin/main`, rebase first:
```bash
git pull --rebase origin main
```

### 0b: Verify Branch is Up to Date
```bash
git fetch origin
git status
```

If the branch is behind `origin/main`, rebase first:
```bash
git pull --rebase origin main
```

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

| Pattern | App/Area |
|---------|----------|
| `apps/platform/**` | Platform (Elixir/Phoenix) |
| `apps/web/**` | Web (React/Vite) |
| `infra/**/*.tf`, `infra/**/*.tfvars`, `mise.toml` | Infra (OpenTofu) |
| `infra/helm/**` | Infra (Helm) |
| `infra/kubernetes/templates/**` | Infra (K8s) |
| `AGENTS.md`, `apps/**/AGENTS.md` | Agent docs |
| `README.md`, `docs/**` | Human docs |
| `.beads/**` | Beads metadata |

## Step 2: Run Quality Gates

Run checks **only for apps that had changes**. If no code changes in an app, skip its gates.

### Platform Quality Gates

```bash
cd apps/platform
MIX_ENV=test mix deps.get --only test
mix compile --warnings-as-errors
mix lint.ci
mix dialyzer
mix coveralls.json
```

**Failure conditions:**
- `compile --warnings-as-errors` exits non-zero
- `lint.ci` (formatter or credo) exits non-zero
- `dialyzer` exits non-zero
- `coveralls.json` exits non-zero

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

## Step 3: Capture & Compare Coverage

This step ensures you do not reduce test coverage compared to `main`. **Run this for every app that had code changes.**

We use a Rust-based quality gate script located at `.agents/skills/quality-gate/scripts/quality-gate/`. The script handles coverage extraction, baseline comparison, and report generation.

### Prerequisites

Ensure Rust is installed via `mise`:
```bash
mise install  # Installs rust from mise.toml if not already present
```

### 3a: Extract Current Coverage

Run the quality gate to generate a report:
```bash
cd .agents/skills/quality-gate/scripts/quality-gate
cargo run
```

This will:
- Extract Platform coverage from `apps/platform/cover/excoveralls.json`
- Extract Web coverage from `apps/web/coverage/coverage-final.json` (weighted: 50% statements, 30% functions, 20% branches)
- Compare against the baseline in `.coverage-baseline.json`
- Print a pass/fail report

### 3b: Fetch Main Branch Baseline

Check for a stored baseline first:
```bash
cat .coverage-baseline.json 2>/dev/null || echo "No local baseline"
```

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

### 3c: Compare and Enforce

The Rust script enforces the rule automatically: **Coverage must stay the same or improve — any drop, even 0.01%, blocks the commit.**

Example output:
```
✅ Platform: 87.12% (main: 87.12%, delta: 0.00%)
✅ Web: 91.20% (main: 90.80%, delta: +0.40%)

✅ VERDICT: READY TO COMMIT
```

Example failure:
```
❌ Platform: 85.64% (main: 87.12%, delta: -1.48%)
✅ Web: 91.20% (main: 90.80%, delta: +0.40%)

❌ VERDICT: BLOCKED — Coverage regression detected
```

If coverage dropped: **add tests to cover the new/updated code until coverage is equal to or greater than main**, then re-run Step 2-3.

### 3d: Coverage Exceptions — Defensive / Unreachable Code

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

## Step 4: Verify Beads Status

FluxVale uses `bd` (beads) for issue tracking. Before committing, ensure work tracking is accurate.

### 4a: Check Claimed Work
```bash
bd ready
```

Look for issues with `◐ in_progress` status claimed by you.

### 4b: Update Completed Work
If you finished a task:
```bash
# If the issue is complete
bd close <issue-id>

# If partially done, update status
bd update <issue-id> --status <status>
```

### 4c: Ensure Linked Epics/Tasks
If your changes relate to an open epic or task, verify the parent issue reflects progress. Add a comment if needed:
```bash
bd comment <issue-id> "Implemented X in commit <sha>"
```

**Do not commit if beads is out of sync with reality.** Close or update issues first.

## Step 5: Documentation Sync

Check if code changes require documentation updates. **If docs are stale, update them before committing.**

| If you changed... | You must update... |
|-------------------|-------------------|
| `apps/platform/lib/flux_vale/**` (domain logic) | `apps/platform/AGENTS.md` if patterns changed |
| `apps/platform/lib/flux_vale_web/**` (web layer) | `apps/platform/AGENTS.md` if APIs/LiveView patterns changed |
| `apps/web/src/api/**` | `apps/web/AGENTS.md` if API client patterns changed |
| `apps/web/src/pages/**` or `src/components/**` | `apps/web/AGENTS.md` if new UI patterns introduced |
| Cross-app communication | Root `AGENTS.md` |
| `infra/**/*.tf`, cluster setup | `docs/infra/**` or root `AGENTS.md` Infra section |
| `README.md` content | Human-facing `README.md` |

**Rule of thumb:** If another engineer (or future you) would need to know something to work in this area, document it in the relevant `AGENTS.md`.

### 5b: Changelog Updates

**Changelogs are for users and operators.** They answer "what changed and why?" Only user-facing, significant changes belong in the changelog. Infrastructure changes (CI/CD, K8s manifests, deploy scripts) do NOT.

**Rules:**

| If you changed... | Changelog needed? | Notes |
|-------------------|-------------------|-------|
| `apps/platform/**` (user-facing code) | Ask engineer | Offer your recommendation |
| `apps/web/**` (user-facing code) | Ask engineer | Offer your recommendation |
| `apps/**` (internal refactor, tests, tooling) | No | Unless it affects user behavior |
| Infrastructure (`infra/`, `.github/workflows`) | No | Users don't care |
| Both apps | Ask per app | Each app has its own CHANGELOG |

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

### 5c: Beads Task Documentation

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

## Step 6: Final Report & Go/No-Go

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

- **All green (✅)** → Automatically push branch, create PR (Step 7), then **wait for CI checks to pass (Step 8) and automated code review to complete (Step 9) before declaring done**. Local gates passing does NOT mean the work is ready for review.
- **Any red (❌)** → Fix the issue, re-run the failing steps, then re-evaluate
- **Coverage dropped > 0%** → Add tests until coverage is equal to or exceeds main
  - *Exception:* Defensive/unreachable code may be skipped with `coveralls-ignore` / `istanbul ignore` **only after explicit engineer approval** (see Step 3d)
- **Missing beads task** → Create and claim a beads issue before proceeding (Step 0b)
- **Beads out of sync** → Update beads first
- **Missing beads task doc** → Create or update `docs/beads/<issue-id>.md` before committing (Step 5b)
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

## Step 7: Push & Create PR

After the quality gate report shows all green, **proceed automatically.** Push the branch and create the PR without asking for approval.

### 7a: Push
```bash
git push -u origin $(git branch --show-current)
```

### 7b: Create PR via GitHub CLI
```bash
gh pr create --title "<descriptive title>" --body "$(cat <<'EOF'
## Summary
- What changed and why
- Link to related beads issue if applicable: fluxvale-XXX
- Any notes for reviewers
EOF
)"
```

**PR title style:** Use the same normal descriptive style as commit messages. Match the PR title to the branch's purpose:

```
gh pr create --title "Add Pod Management UI" --body "..."
gh pr create --title "Fix magic link authentication" --body "..."
gh pr create --title "Setup Beads issue tracking" --body "..."
```

**Any follow-up changes** can be added as new commits on the same branch and will be reflected in the same PR automatically.

## Step 8: Wait for CI Checks to Pass

After creating the PR, **wait for all GitHub Actions checks to pass** before declaring the work complete. This is the ultimate signal that the code is truly ready.

### 8a: Check PR Status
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

### 8b: What to Do If Checks Fail
If any CI check fails:
1. Read the failure logs: `gh run view <run-id>` or click the check in the PR
2. Fix the issue locally
3. Commit the fix: `git add -A && git commit -m "Fix <issue>"`
4. Push: `git push`
5. The fix automatically updates the existing PR
6. Re-run Step 8a and wait again

### 8c: What to Do If Checks Fail
If any CI check fails:
1. Read the failure logs: `gh run view <run-id>` or click the check in the PR
2. Fix the issue locally
3. Commit the fix: `git add -A && git commit -m "Fix <issue>"`
4. Push: `git push`
5. The fix automatically updates the existing PR
6. Re-run Step 8a and wait again

## Step 9: Automated Code Review

After CI checks pass, **run a one-shot automated code review** before handing off to the engineer. This catches issues that automated gates (lint, tests, coverage) cannot detect: logic errors, security concerns, maintainability problems, and missing edge cases.

### 9a: Get the PR Diff

```bash
# Get the PR number
PR_NUMBER=$(gh pr view --json number --jq '.number')

# Get the full diff
git fetch origin
git diff origin/main...HEAD
```

### 9b: Spawn Tech-Specific Code Review Subagent

Based on the changed files from Step 1, invoke the appropriate specialized review skill. Use the `explore` subagent type (Haiku model, fast and low-cost) with read-only restrictions.

| Changed Files | Review Skill |
|---|---|
| `apps/platform/lib/flux_vale/**` (non-web) | `review-elixir` |
| `apps/platform/lib/flux_vale_web/**` | `review-phoenix` |
| `apps/platform/lib/flux_vale/domains/**` (Ash resources) | `review-ash-framework` |
| `apps/web/**` | `review-typescript-react-vite` |
| `infra/ansible/**` | `review-ansible` |
| `infra/kubernetes/**` or `infra/helm/**` | `review-kubernetes-helm` |
| `infra/opentofu/**` or `**/*.tf` | `review-opentofu-terraform` |
| `Dockerfile*` or `docker-compose*` | `review-docker` |
| `.github/workflows/**` | `review-github-actions` |
| `priv/repo/migrations/**` | `review-postgresql` |
| `infra/helm/traefik/**` or `infra/kubernetes/ingress-routes/**` | `review-traefik` |
| `infra/flux/**` | `review-fluxcd-gitops` |
| Multiple areas | Run relevant skills in parallel, or use the most critical one |

```
Task: Review the following PR diff using the <appropriate-skill> skill.

<full diff output>

Check all items in the Review Checklist from the skill.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

### 9c: Apply Review Feedback (If Any)

- **If subagent responds `CODE_REVIEW_APPROVED`** → Proceed to Step 10 (Engineer Handoff)
- **If subagent finds issues**:
  1. Read the feedback carefully
  2. Apply the fixes locally
  3. Run affected quality gates from Step 2 for the changed files
  4. Commit: `git add -A && git commit -m "Address automated code review feedback"`
  5. Push: `git push`
  6. Re-run Step 8a (wait for CI) and Step 9 **one more time**
  7. If issues are found again, proceed to Step 10 with the subagent's feedback included in the handoff message

**Max one fix round.** Do not loop more than once. If the subagent still finds issues after the first round of fixes, hand off to the engineer with the feedback rather than iterating further.

### 9d: Cost and Context Management

- The subagent runs in its own context window — the review results return as a summary, keeping the main conversation clean
- Use `explore` (Haiku) to minimize cost; the review is a single pass, not a conversation
- If the PR diff is very large (>500 lines), ask the subagent to focus on the most critical files rather than every line

## Step 10: Hand Off for Engineer Review

**Only after CI checks are green AND automated code review is complete**, inform the engineer that the work is ready for review.

**CRITICAL: You MUST halt here. Do not proceed to any merge action.**

### Step 10a: HALT — Do Not Proceed

After sending the handoff message below, **STOP. Take no further action.** The workflow is paused until the engineer responds.

Your role in quality-gate ends here. The `pr-approval` skill will handle merging if and when the engineer explicitly approves.

### Step 10b: Self-Check (Mandatory Before Any Action)

Before typing any command or message after the handoff, ask yourself:
- Did the engineer say "approve", "ship it", "merge it", or "I'm happy with this" in their LAST message?
- If NO → **STOP. Do not merge. Wait for a response.**
- If YES → Load the `pr-approval` skill and let it handle the merge.

**If you catch yourself about to run `gh pr merge` or any merge command without the engineer explicitly approving in their most recent message, STOP immediately and ask: "Do you approve merging this PR?"**

### Step 10c: Send Handoff Message

Use this template (includes an explicit question):

> "All quality gates passed locally, all CI checks passed on the PR, and automated code review is complete. The work is ready for your review.
>
> Here's the summary:
> [paste the Step 6 report]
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

### Step 10d: Transition to PR-Approval

When the engineer responds with explicit approval (e.g., "I approve", "ship it", "merge it"):
1. Load the `pr-approval` skill
2. Let it guide you through the merge
3. Do NOT attempt to merge directly from within quality-gate

If the engineer provides feedback instead of approval:
1. Apply the fixes
2. Commit and push
3. Re-run Step 8 (wait for CI) and Step 9 (automated review)
4. Return to Step 10 (hand off again)

## Post-Commit / Post-Push (MANDATORY)

After pushing:

```bash
git status  # MUST show "up to date with origin"
```

If push fails, resolve and retry until it succeeds. **Work is NOT complete until `git push` succeeds.**

## Troubleshooting

| Problem | Solution |
|---------|----------|
| `mix dialyzer` takes too long | It caches PLTs; subsequent runs are faster. Do not skip. |
| `npm ci` fails | Ensure you're in `apps/web/`, not monorepo root |
| Coverage baseline creation is slow | It's a one-time cost. After `.coverage-baseline.json` exists, comparisons are instant. |
| Can't find `bd` command | Run `bd bootstrap` first (see root `AGENTS.md`) |
| `git stash` conflicts during baseline | Use `git stash push -m "quality-gate"` and carefully resolve after popping |

## One-Line Usage

For power users, the full checklist can be triggered with:
```
Run the quality gate
```
