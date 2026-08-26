---
name: task-planning
description: Instructs the agent to post a plan comment on the GitHub issue before starting implementation work, so the plan can be discussed with the user/engineer first.
when_to_use: Activate whenever the user asks to start work on a GitHub issue, or when claiming a new task, or the user says "let's plan this first".
---

# Task Planning

This skill ensures every piece of work is **planned before it is built**. It forces a pause between "we agreed to do this" and "the first line of code is written."

## When to Use

Activate this skill whenever:

- The user says "let's work on X" or "start task Y"
- You claim a GitHub issue (`gh issue edit <N> --add-assignee @me`)
- The user says "plan this out first" or "let's design this"
- You're about to create a new branch and start coding
- The user asks "what's the plan for X?"

## Rule: Plan Before You Code

**Never write implementation code until a plan comment exists on the issue and the user has seen it.**

This rule exists so that:

- The user can correct misunderstandings before time is wasted
- Decisions are captured for future engineers
- Scope creep is caught early
- The agent doesn't charge ahead with a wrong assumption

## Step 0: Assess Scope and Set Up a Worktree

Before planning, do two things **in order**. Skipping this is how a multi-layer feature becomes one mega-PR and how the main working copy gets dirtied.

### 0a: Assess scope — epic or single task?

Judge whether the work spans multiple **independent deliverables** (e.g. a data model vs. a UI vs. a seed vs. infra), each of which could ship as its own PR. Soft heuristic: if the task touches **more than one app** (`apps/platform` + `apps/web` + `infra`) or **more than three distinct layers**, propose splitting it into an epic using the `create-epic` skill and **STOP** for confirmation before planning further.

- If it splits → load `create-epic`, propose the breakdown, wait for approval. Do not plan the children in detail until the split is agreed.
- If it's a single cohesive task → continue to 0b.

**Also assess PR size**: if the likely diff exceeds ~6 source files or ~300 lines, proactively propose splitting into two sequenced PRs **before** writing a combined plan. Writing a combined plan first and splitting it later wastes time on doc rewrites. Look for a natural seam (e.g. "write side" vs. "read side" of a data linkage, "backend endpoint" vs. "frontend consumption") and propose the split up front.

Relatedness is a reason to **sequence** PRs, not to bundle them. Interdependent edits that must land together (e.g. an AGENTS.md change and the skill it references) are one task; separable layers are not.

### 0b: Create a worktree off `origin/main`

**Always work in a git worktree, never in the main working copy.** This keeps `main` clean (`HEAD` at `origin/main`, never dirty) and lets another agent work in parallel. Follow the `worktree-workflow` skill:

```bash
git fetch origin
git worktree add ../fluxvale-<N> -b <N>-<short-slug> origin/main
cd ../fluxvale-<N>
```

where `<N>` is the GitHub issue number (e.g. `335-github-issues-migration`).

All subsequent work happens inside the worktree.

## Step 1: Check for an Existing Plan

Before writing anything, check the issue thread for an existing plan comment:

```bash
gh issue view <N> --comments
```

- **If a plan comment exists and is complete** → Show the user a brief summary and ask if anything has changed
- **If a plan comment exists but is stale/incomplete** → Update it (`gh issue comment <N> --edit-last` or a new comment superseding it)
- **If no plan exists** → Post one now (Step 2)

## Step 2: Resolve Ambiguities, Then Post the Plan Comment

### 2a: Clarify ambiguous UX/interaction direction first

Before writing a detailed plan, scan the issue description for ambiguity in **user-facing behavior** — interaction patterns, entry points, flow ordering, modal vs. page, etc. If the issue describes *what* to build but leaves *how* the user gets there* open to interpretation, **ask the engineer to clarify the intended UX direction before committing to a plan.**

This is the most common source of wasted planning effort: the agent picks one UX interpretation, writes a full plan around it, and the engineer redirects to a different approach. A 30-second question saves a full plan-and-pivot cycle.

> **Example:** An issue says "one-click deploy flow from the catalog." This could mean:
> - A dedicated deploy route opened from the catalog card, OR
> - An app picker added to the existing create form that the catalog deep-links into.
>
> Ask: "Should the deploy flow be a dedicated page launched from the catalog, or should the catalog app picker live inside the existing pod create form?" — then plan around the answer.

If the issue is unambiguous about UX, skip this step.

### 2b: Post the Plan Comment

Post the plan as a comment on the issue:

```bash
gh issue comment <N> --body-file /tmp/plan.md
```

**Plan comment structure** (all sections required):

```markdown
## Plan

### Goal
One sentence describing what this task achieves.

> Good: "Create an Ansible role that configures fail2ban for SSH brute-force protection."
> Bad: "Work on fail2ban."

### Context
Why this task exists, what problem it solves, where it fits in the roadmap — what epic it belongs to, what tasks precede/follow it, key technical constraints.

### Decisions
Architectural/design decisions made **during planning** (before coding):
technology choices, scope boundaries (IN/OUT), integration points, default values.
It's okay if this starts sparse — add to it as implementation reveals decisions
(new decisions go in follow-up comments, or edit the plan comment).

### References
Links to relevant code, PRs, docs, or related issues.

### Validation
How the work will be verified: test commands, expected output, manual steps,
CI checks that must pass. If unknown yet: "_To be determined during implementation._"
```

Label the comment clearly (`## Plan`) so it's findable in the thread — it is the durable plan of record for this task.

## Step 3: Present the Plan to the User

After posting, **show the user a summary of the plan** — not the full comment unless they ask.

**What to present:**
1. The **Goal** (1 sentence)
2. The **Decisions** — this is what the user is most likely to disagree with
3. Any open questions or unknowns
4. A link to the plan comment

> Here's the plan for fail2ban (#311):
>
> **Goal:** Create an Ansible role that configures fail2ban for SSH brute-force protection.
>
> **Key decisions:**
> - SSH jail only (no HTTP/HTTPS jails — post-launch scope)
> - maxretry=3, findtime=600s, bantime=3600s
> - systemd backend (Debian 12 default)
> - iptables-multiport ban action (integrates with existing UFW)
>
> **Plan comment:** https://github.com/fluxvale/fluxvale/issues/311#issuecomment-...
>
> **Open question:** Should we also whitelist the engineer's home IP to prevent accidental self-lockout?

## Step 4: Wait for an Explicit Approval Signal

**Do NOT proceed to implementation until the engineer gives an explicit go-signal.** This is a separate, deliberate gate — it is NOT satisfied by the engineer answering a design question or reacting positively to the plan. The most common mistake is treating an answer to a Decisions question as approval to start coding. It is not.

Acceptable go-signals (canonical for the planning gate; the merge-approval gate is defined separately in `branch-hygiene` Rule 2):
- "begin", "start coding", "proceed", "plan approved", "go ahead and start", "yes please get started"

What does **NOT** count as approval:
- Answering a Decisions question ("we should only use App", "use Postgres")
- A positive reaction with no action verb ("looks good", "interesting", "makes sense")
- Silence, or a follow-up question

If the plan changes during discussion (new Decisions, scope adjustment), **re-require** an explicit go-signal before coding — an earlier signal does not carry over a plan change.

The engineer may:
- Approve the plan as-is → Proceed to Step 5
- Request changes → Update the plan comment, go back to Step 3, then re-confirm approval
- Add constraints → Update Decisions, then re-confirm approval
- Ask follow-up questions → Answer, then re-confirm approval

When in doubt about whether you have approval, **ask**: "That answers the design question — do I have the go-ahead to start implementing?"

**If the engineer explicitly says "skip planning, just do it"** → Document that decision in the plan comment under Decisions (`- **Planning waived:** User requested immediate implementation.`) and proceed.

## Step 5: Update the Issue During Implementation

As you build, keep the issue thread current:

- Add new decisions as comments (or edit the plan comment)
- Fill the Validation section once you know how to test
- When the PR opens, comment its URL on the issue (see `quality-gate` Step 8c)

**The issue thread is the living record.** It should reflect the final state of the implementation, not just the initial plan.

## Step 6: Finalize on Completion

When the task is done, ensure the thread is complete:

- All decisions documented
- Validation results posted (a short comment with what was run and the outcome)
- The PR includes `Fixes #N` so the issue closes on merge; for a multi-PR task, comment each PR and close the issue manually when the final PR lands

## One-Line Usage

To trigger this skill:
```
Let's plan this first
```

Or simply claim an issue and the skill will guide you:
```bash
gh issue edit <N> --add-assignee @me
gh project item-edit ...   # move the board card to In Progress
```

## Edge Cases

### The user says "just start coding"
Respect the user's authority, but capture the plan retroactively:
1. Post the plan comment with what you know
2. Add a Decision: `User requested immediate implementation; plan captured retroactively`
3. Proceed with implementation
4. Fill in Validation as you go

### The task is tiny (one-liner)
Even small tasks benefit from a minimal plan comment:
```markdown
## Plan
**Goal:** Fix typo in error message.
**Decisions:** Direct edit, no tests needed (typo only).
**Validation:** Visual confirmation in UI.
```

### Multiple related tasks
If you're starting several tasks at once, post plan comments in parallel, then present them together.

## Verification Checklist

Before writing code, confirm:
- [ ] GitHub issue exists and is assigned to you (`gh issue view <N>`)
- [ ] Plan comment posted on the issue with Goal, Context, Decisions, References, Validation sections
- [ ] User has seen the plan and given an **explicit go-signal** to implement (not just answered a design question) — or waived planning
- [ ] Worktree created off `origin/main` with branch `<N>-<short-slug>`; not working in the main working copy
- [ ] Board card moved to **In Progress**
- [ ] **Live server execution flagged** — If the plan involves executing commands on a remote/live server (Ansible, Terraform, kubectl against real infrastructure), add a Decision note: `⚠️ Live server execution required — must ask for permission before applying (see AGENTS.md Live Server Execution Rule)`. This ensures the agent does not silently proceed to real execution later.
