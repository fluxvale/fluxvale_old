---
name: pr-approval
description: Handles the PR approval workflow when an engineer is satisfied with changes. Verifies issue linkage, merges the PR, moves the board card to Done, cleans up the branch, and confirms completion.
when_to_use: Activate when the engineer says they approve a PR, consider the work done, or tells you to merge a PR they have reviewed.
---

# PR Approval Workflow

This skill handles the end-to-end approval and merge flow for a reviewed PR. It ensures the issue, board, and codebase stay in sync.

## When to Use

Activate this skill **only** when the engineer gives **explicit approval** to merge, using unambiguous phrases like:

- "I approve these changes"
- "This looks good, merge it"
- "Ship it"
- "Merge the PR"
- "I'm happy with this"

**Do NOT activate this skill** for vague or informal statements like "looks good", "let's get this merged", or "CI passed". When in doubt, ask for explicit approval before merging.

**NEVER self-approve.** Completing review feedback, fixing issues, or passing CI does **not** constitute approval. You must receive an explicit "approve/ship/merge" message from the engineer **after** all fixes are complete. If you are unsure whether the engineer approved, **ask for confirmation before merging.**

See `branch-hygiene` skill for the full merge approval policy.

## Quick Decision Tree

```
Engineer approves a PR
├── Verify explicit approval in engineer's LAST message
│   └── If the last message was review feedback, questions, or "address this" → STOP
│       → Ask: "All feedback is addressed. Do you approve the merge?"
│
├── Identify PR and its GitHub issue
│   └── From the PR body's closing keyword, branch name (<N>-…), or PR context
│
├── Pre-merge verification (MANDATORY)
│   ├── CI checks green on the PR
│   ├── Closing keyword present (or deliberately absent for partial delivery — see Step 2)
│   └── Board card sits in In Review
│       └── If any missing → fix them NOW before merge
│
├── Merge the PR
│   ├── No new commit since the green CI run → gh pr merge --squash --delete-branch=false
│   └── A commit landed after the green run  → gh pr merge --squash --auto + poll until MERGED
│
└── Post-merge sync
    ├── Verify the issue auto-closed (or close it manually for partial deliveries' final PR)
    ├── Comment the outcome on the issue
    ├── Move the board card → Done
    └── Clean up branch/worktree
```

## Step 0: Verify Explicit Approval (MANDATORY)

Before doing anything else, confirm the engineer's **most recent message** contains explicit approval language. Review feedback, task assignments, questions, or instructions like "address this" are **not** approvals.

- **If the engineer's last message says "I approve", "ship it", "merge it", "I'm happy with this"** → proceed to Step 1.
- **If the engineer's last message was review feedback, questions, or task instructions** → **STOP**. Do not proceed. Ask: "All feedback has been addressed. Do you approve the merge?"
- **If you are unsure** → **STOP**. Ask: "Do you approve merging this PR?"

**Never infer approval from context.** Only the engineer can approve their own PR.

### Batch / Sequential Work (CRITICAL)

When the user asks to work through a list of tasks ("do all of these one by one", "let's continue to the next"):

- Each task is authorized to **START** (implement, test, create PR).
- **Each PR merge still requires its own explicit approval.** "Continue to the next" means implement the next task — do **NOT** merge the current PR without asking.
- Approval for PR #1 does **NOT** carry over to PR #2. After each merge, re-load this skill and re-verify explicit approval before the next merge.
- If you find yourself running `gh pr merge` without the engineer having explicitly approved _that specific PR_ in their _most recent message_, **STOP immediately** and ask.

### Self-Check: Did You Skip the Handoff?

If you find yourself about to merge a PR but have NOT completed the quality-gate Step 11 handoff (where you asked the engineer to review and approve):

1. **STOP** — do not merge
2. Go back to quality-gate Step 11 and send the handoff message
3. Wait for the engineer's explicit approval
4. Only then load this skill and proceed

**The pr-approval skill is the ONLY place where merging happens.** If you are merging from anywhere else (quality-gate, branch-hygiene, or ad-hoc), you are violating the workflow.

## Step 1: Identify the PR and Its Issue

Determine which PR the engineer is approving:

1. **Current branch** (if on a feature branch): branches named `<N>-<slug>` (e.g. `335-github-issues-migration`) → issue is `#N`. `pm/` branches → PM-only, no issue expected.
2. **Recent PR activity**: if the conversation was about a specific PR, use that PR number.
3. **The PR body**: the closing keyword (`Fixes #N` / `Closes #N`) names the issue directly.
4. **Ask the engineer** if ambiguous: "Which PR are you approving?"

```bash
gh pr view <N> --json body,state,mergeStateStatus --jq '{body, state, mergeStateStatus}'
```

## Step 2: Pre-Merge Verification (MANDATORY)

**Do not proceed to merge until all three checks pass.**

### 2a: CI green

```bash
gh pr checks <PR>          # all checks must be pass
```

If a check is failing or pending, stop — fix/wait first. (A green job can hide a failed `continue-on-error` step; see quality-gate Step 9.)

### 2b: Issue linkage correct

- **Full delivery:** PR body contains `Fixes #N` (or `Closes #N`). Merge will auto-close the issue. Verify the issue is still open.
- **Partial delivery** (PR 1 of 2 for one issue): the PR body must **NOT** contain a closing keyword — link the PR in an issue comment instead. Verify the keyword's absence; an accidental `Fixes #N` would close the issue prematurely.
- **PM-only branch (`pm/…`):** no issue — skip this check.

If there's no issue for non-PM work, do **not** block the merge on it — file the gap: remind the engineer ("Every unit of work should have an issue — should I create one retroactively and link this PR?") and continue.

### 2c: Board card in In Review

The card for the issue (if any) should be in **In Review** — it's about to become Done. Verify with `gh project item-list 1 --owner fluxvale`. Not a blocker; fix it post-merge if stale.

## Step 3: Merge the PR

Default to **squash merge** unless the PR has multiple logically distinct commits worth preserving. **Always use `--delete-branch=false`** — branch deletion is handled explicitly in Step 5 to ensure proper cleanup order.

> **Workflow-file PRs need the `workflow` scope.** If the PR modifies `.github/workflows/**`, `gh pr merge` requires the token's `workflow` scope (refresh with `gh auth refresh -h github.com -s workflow` if missing) — otherwise both `gh pr merge` (*"base branch policy prohibits"*) and `--auto` fail. Don't poll `--auto` if the scope is missing — it can't be enabled. Either refresh the token and retry, or hand off to the engineer for a UI merge. See root AGENTS.md "GitHub Actions automation gotchas". (Concrete case: PR #329.)

### Path A: No new commit since the green CI run (the common case)

```bash
gh pr merge --squash --delete-branch=false
```

### Path B: A commit landed after the green run (CI re-triggered)

A fresh commit means checks are re-running and a direct merge returns `BLOCKED` (`mergeStateStatus: BLOCKED`). Do **not** wait-then-merge manually — queue an auto-merge and poll until it lands:

```bash
# Queue the merge — GitHub fires it the moment CI passes.
gh pr merge --squash --delete-branch=false --auto

# Poll until MERGED. Bounded: ~20 attempts × 30 s = 10 min ceiling.
N=<PR number>
for i in $(seq 1 20); do
  [ "$(gh pr view "$N" --json state --jq '.state')" = "MERGED" ] && break
  sleep 30
done
```

- If `--auto` is rejected (auto-merge disabled for the repo), fall back to `gh pr checks "$N" --watch` then a direct `gh pr merge --squash --delete-branch=false`.
- If the poll loop exhausts 20 attempts without `MERGED`, **do not loop forever** — report the current state (`gh pr view "$N" --json state,mergeStateStatus`) and hand off to the engineer.

### Other merge failures

If `gh pr merge` fails because of unreviewed changes or genuine branch-protection rules (not the `BLOCKED`-from-CI case above), report the error and ask the engineer to merge manually or adjust settings.

## Step 4: Post-Merge Sync

### 4a: Verify the issue closed

For a full delivery, the closing keyword closed the issue on merge:

```bash
gh issue view <N> --json state --jq .state   # expect CLOSED
```

For a **partial delivery**, the issue stays open — comment the merged PR URL on it so the thread tracks delivery progress, and close it manually only when the **final** PR lands:

```bash
gh issue comment <N> --body "PR #<M> merged (1 of 2). Remaining: <next PR scope>."
gh issue close <N> --comment "Delivered via PR #<M>."   # final PR only
```

### 4b: Comment the outcome

Post a one-line completion summary on the issue (what was delivered, PR number) — the thread's durable record:

```bash
gh issue comment <N> --body "Merged via PR #<M>: <one-line outcome>."
```

(Skip if the auto-generated merge-close comment already says enough — the outcome line is for the "what did we actually get" summary.)

### 4c: Move the board card to Done

```bash
gh project item-edit --id <item-id> --project-id <project-id> \
  --field-id <status-field-id> --single-select-option-id <done-option-id>
```

(Item/field/option IDs come from `gh project item-list` / `field-list` — see root AGENTS.md "Issue Tracking".)

## Step 5: Clean Up

After the PR is merged:

```bash
# Switch context to main. Two cases:
#
# 1. Working in the MAIN REPO (no worktree): just check out main.
git checkout main
#
# 2. Working in a WORKTREE: `git checkout main` FAILS because main is
#    already checked out by the primary working copy. Instead, `cd` to the
#    primary repo and run the rest of the cleanup from there:
#       cd ~/Work/FluxVale/fluxvale   # path to main repo, NOT the worktree
#    Then remove the worktree explicitly (see "If you started in a worktree"
#    below). See `worktree-workflow` Step 4 for the canonical pattern.

# Pull the merged changes
git pull origin main

# Verify main is up to date
git status  # should be clean

# Delete the local feature branch.
# Use -D (force) if the branch was squash-merged — squash doesn't preserve
# the original commits on the branch, so -d (safe) refuses.
git branch -D <branch-name>

# Delete the remote feature branch (if not already deleted by GitHub)
git push origin --delete <branch-name> 2>/dev/null || echo "Remote branch already deleted"
```

**If you started in a worktree** (the normal case per `worktree-workflow`), also remove the worktree directory explicitly — `git branch -D` does not clean up the working tree:

```bash
cd ~/Work/FluxVale/fluxvale              # back to the main repo
git worktree remove ../fluxvale-<N>      # removes the worktree directory
git worktree prune                       # cleans up stale worktree metadata
```

## Step 6: Confirm to the Engineer

Provide a concise completion summary:

> ✅ **All done.**
>
> - **PR #N** merged
> - **Issue** #N closed (via `Fixes #N`) — outcome comment posted
> - **Board** card moved to Done
> - **Branch** `<branch-name>` deleted
> - **Main** is up to date
>
> You're ready for the next task.

**Offer a retro (if this was the session's final merge):** If this merge concluded the session (not a partial delivery of a multi-PR task), offer to run the `session-retrospective` skill to capture any friction while it's fresh — e.g. "Want a quick retro on this session before we move on?" This is an offer, not a gate; skip it if the engineer declines or the session continues into another task.

## Edge Cases

### PR Already Merged

If the engineer already merged the PR manually before saying "approve":

- Skip Step 3 (merge)
- Still run Step 4 (post-merge sync: verify issue closed, comment outcome, board → Done)
- Proceed to Step 5 (cleanup)

### Branch Protection Blocks Merge

If `gh pr merge` fails due to branch protection:

- Report the specific error
- Ask the engineer to merge manually or adjust protection rules
- After manual merge, proceed with Step 4 and Step 5

### Issue missing for non-PM work

- Check if the branch is a `pm/` branch. If yes, proceed normally — PM-only work doesn't require an issue.
- If it's a code branch without a linked issue, don't block the merge — file the gap: remind the engineer ("Every unit of work should have an issue — should I create one retroactively and link this PR?") and continue.

### Agent merged without explicit approval

If you discover that a previous agent (or you) merged a PR without the engineer's explicit approval:

- **Do NOT attempt to undo the merge** (revert, force-push, or reset) without the engineer's explicit permission.
- **Report it immediately.** Tell the engineer: "This PR was merged without your explicit approval. I should not have proceeded. The merge commit is `<oid>` on `main`. Do you want me to revert it?"
- **Wait for the engineer's direction.** They may accept the merge as-is, or they may ask you to open a revert PR.
- **Update this skill** if the root cause was a gap in the skill instructions.

## One-Line Usage

For power users, the approval workflow can be triggered with:

```
Approve and merge this PR
```

Or:

```
This work is done — close it out
```
