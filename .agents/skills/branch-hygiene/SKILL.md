---
name: branch-hygiene
description: Enforces branch creation rules and merge approval workflow. Prevents creating new work branches from non-main branches, and prevents self-merging PRs without explicit engineer approval.
when_to_use: Activate whenever creating a new branch, switching branches for new work, or when the user asks to create a PR, make a PR, or merge a PR.
---

# Branch Hygiene

This skill prevents two common and costly mistakes:
1. **Branch pollution** — creating a new branch from a feature branch instead of `main`
2. **Unauthorized merges** — merging a PR without explicit engineer approval

## When to Use

Activate this skill whenever:
- Creating a new branch for any work
- The user asks to "merge this PR", "ship it", "make the PR", "create a PR", or "open a PR"
- The user says "I'm done", "wrap up", or "PR is ready" (combine with quality-gate)
- Switching contexts to start a new piece of work while on a feature branch

## Rule 1: Always Branch from Main

**Before creating any new branch, you MUST be on `main`.** No exceptions.

### 1a: Check Current Branch
```bash
git branch --show-current
```

### 1b: If NOT on main — Switch First
If the current branch is anything other than `main` (e.g., `335-github-issues-migration`, `feat/435-add-quality-gate-agent-skill`):

```bash
# ALWAYS switch to main first
git checkout main

# Pull latest to ensure you're up to date
git pull origin main

# Verify
git status  # MUST show "Your branch is up to date with 'origin/main'"
```

**Never create a branch from a feature branch.** This contaminates the new branch with unrelated commits, makes PRs confusing, and can accidentally merge unfinished work.

### 1c: Create the New Branch from Main
Only after confirming you're on `main`:

```bash
git checkout -b <new-branch-name>
```

### 1d: Verification Checklist
Before writing any code, confirm:
- [ ] `git branch --show-current` returns the **new branch name**
- [ ] `git log --oneline -3` shows commits that are on `main` (not feature branch commits)
- [ ] `git diff origin/main...HEAD --stat` shows **no changes** (empty output)

If any check fails, stop and investigate. Do not proceed with code changes until the branch is clean.

## Rule 2: No Self-Merging Without Explicit Approval

**You MUST NOT merge any PR unless the engineer explicitly tells you to.**

### What Counts as Explicit Approval
The engineer must use clear, unambiguous language such as:
- "I approve these changes"
- "This looks good, merge it"
- "Ship it"
- "Merge the PR"
- "I'm happy with this, go ahead and merge"

### What Does NOT Count as Approval
Do NOT treat any of the following as approval:
- "Let's get this merged" (could mean "prepare it for review")
- "Looks good" (informal, may not mean merge-ready)
- "Done" (refers to code completion, not approval)
- "CI passed" (technical status, not human approval)
- Silence or lack of response
- Any statement from you (the AI) about the PR being ready

### Approval Is Per-PR — It Never Carries Over

- Batch/sequential work ("do all of these one by one", "continue to the next") authorizes **starting** the next task — never merging the current PR. After every merge, re-arm the gate: the next PR needs its own explicit approval.
- Approval for PR #1 does not carry to PR #2. If you find yourself running `gh pr merge` without fresh explicit approval for _that_ PR in the engineer's _most recent_ message, stop and ask.
- **Debugging urgency is not approval.** Fix PRs discovered during E2E/live validation require approval like any other — even one-liners, even when the fix blocks the validation, even with green CI. Permission to test on a live server does not extend to merging code changes (see `live-server-testing`, "Code Fixes Discovered During Validation").

### Merge Workflow
When the engineer gives explicit approval:

1. **Load the `pr-approval` skill** and follow its workflow
2. **Use `--squash` by default** unless the PR has multiple independent commits worth preserving
3. **Always confirm the merge succeeded** with `git log --oneline -3` on `main`

If the engineer has NOT given explicit approval, do NOT merge. Instead:
- Report that CI passed and the PR is ready for their review
- Wait for their explicit approval before proceeding

## Rule 3: Context Switching Safely

When the user says "let's work on something else" or "do another piece of work" while you're on a feature branch:

### Safe Context Switch
```bash
# 1. Check current state
git status --short

# 2. If there are uncommitted changes, commit them first
git add -A
git commit -m "WIP: <brief description>"

# 3. Push the current branch (preserves work)
git push

# 4. Switch to main for the new work
git checkout main
git pull origin main

# 5. Create the new branch from main
git checkout -b <new-branch-name>
```

### Forbidden: Creating a Branch from a Feature Branch
```bash
# ❌ NEVER DO THIS
git checkout -b new-work  # Creates from current feature branch
git checkout -b new-work main  # This is the correct way
```

## Edge Cases

### Stashing Instead of Committing
If you genuinely cannot commit (rare), use `git stash` before switching to `main`. But prefer committing — stashes are easy to forget.

### Rebasing Existing Work
If the user asks to "rebase our work on top of X":
1. Ensure you're on the feature branch with the work
2. `git fetch origin`
3. `git rebase origin/main` or `git rebase origin/<other-branch>`
4. **Do NOT create a new branch for this** — rebase in place

### The User Says "Merge It" But Hasn't Reviewed
If CI passed and the user says "merge it" without having reviewed the code:
- This IS explicit approval — proceed with the merge
- The engineer is responsible for reviewing; your job is to follow instructions

## Verification Example

**Before creating a new branch, always run:**
```bash
echo "Current branch: $(git branch --show-current)"
echo "Last 3 commits:"
git log --oneline -3
echo "Changes vs main:"
git diff --stat origin/main...HEAD
```

**Expected output for a clean main-based branch:**
```
Current branch: main
Last 3 commits:
abc1234 Add Ansible linting to infra CI workflow (#31)
def5678 Update branch naming rules (#29)
ghi9012 Add PR approval skill (#28)
Changes vs main:
  (empty — nothing to show)
```

## One-Line Usage

To check if you're safe to create a branch:
```
Am I on main?
```

The skill will verify and either confirm or switch you to main before proceeding.

## Post-Incident Recovery

If branch pollution already happened (like the m71.4 + ii2 incident):

1. **Do NOT merge the polluted PR**
2. **Create a clean branch from main** with only the intended changes:
   ```bash
   git checkout main
   git checkout -b clean-branch
   git cherry-pick <commit-hash-of-intended-change>
   ```
3. **Close the polluted PR** and open a clean one
4. **Warn the engineer** that the previous branch was contaminated
