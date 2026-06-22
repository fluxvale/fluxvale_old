---
name: task-planning
description: Instructs the agent to create a planning document under docs/beads/ before starting implementation work, so the plan can be discussed with the user/engineer first.
when_to_use: Activate whenever the user asks to start work on a beads issue, or when claiming a new task, or when the user says "let's plan this first".
---

# Task Planning

This skill ensures every piece of work is **planned before it is built**. It forces a pause between "we agreed to do this" and "the first line of code is written."

## When to Use

Activate this skill whenever:
- The user says "let's work on X" or "start task Y"
- You claim a new beads issue (`bd update <id> --claim`)
- The user says "plan this out first" or "let's design this"
- You're about to create a new branch and start coding
- The user asks "what's the plan for this?"

## Rule: Plan Before You Code

**Never write implementation code until a planning document exists in `docs/beads/` and the user has seen it.**

This rule exists so that:
- The user can correct misunderstandings before time is wasted
- Decisions are captured for future engineers
- Scope creep is caught early
- The agent doesn't charge ahead with a wrong assumption

## Step 0: Assess Scope and Set Up a Worktree

Before planning, do two things **in order**. Skipping these is how a multi-layer feature becomes one mega-PR and how the main working copy gets dirtied.

### 0a: Assess scope — epic or single task?

Judge whether the work spans multiple **independent deliverables** (e.g. a data model vs. a UI vs. a seed vs. infra), each of which could ship as its own PR. Soft heuristic: if the task touches **more than one app** (`apps/platform` + `apps/web` + `infra`) or **more than three distinct layers**, propose splitting it into an epic using the `create-epic` skill and **STOP** for confirmation before planning further.

- If it splits → load `create-epic`, propose the breakdown, wait for approval. Do not plan the children in detail until the split is agreed.
- If it's a single cohesive task → continue to 0b.

**Also assess PR size**: if the likely diff exceeds ~6 source files or ~300 lines, proactively propose splitting into two sequenced PRs **before** writing a combined plan. Writing a combined plan first and splitting it later wastes time on doc rewrites and beads restructuring. Look for a natural seam (e.g. "write side" vs "read side" of a data linkage, "backend endpoint" vs "frontend consumption") and propose the split up front.

Relatedness is a reason to **sequence** PRs, not to bundle them. Interdependent edits that must land together (e.g. an AGENTS.md change and the skill it references) are one task; separable layers are not.

### 0b: Create a worktree off `origin/main`

**Always work in a git worktree, never in the main working copy.** This keeps `main` clean (`HEAD` at `origin/main`, never dirty) and lets another agent work in parallel. Follow the `worktree-workflow` skill:

```bash
git fetch origin
git worktree add ../fluxvale-<id> -b <id>-<short-description> origin/main
cd ../fluxvale-<id>
```

Do all subsequent work — **including writing this planning doc** — inside the worktree. The ONLY exception is a truly trivial one-line edit on an already-clean branch.

## Step 1: Check for Existing Plan

Before creating anything, check if a beads task doc already exists. Remember that tasks belonging to an epic live inside the epic directory:

```bash
# Check root-level docs (standalone tasks)
ls docs/beads/fluxvale-<id>.md 2>/dev/null

# Check epic subdirectory (tasks within an epic)
ls docs/beads/fluxvale-<epic>/fluxvale-<id>.md 2>/dev/null
```

- **If a doc exists and is complete** → Show the user a brief summary and ask if anything has changed
- **If a doc exists but is stale/incomplete** → Update it with current understanding
- **If no doc exists** → Create one now (Step 2)

## Step 2: Resolve Ambiguities, Then Create the Planning Document

### 2a: Clarify ambiguous UX/interaction direction first

Before writing a detailed plan, scan the issue description for ambiguity in **user-facing behavior** — interaction patterns, entry points, flow ordering, modal vs. page, etc. If the issue describes *what* to build but leaves *how the user gets there* open to interpretation, **ask the engineer to clarify the intended UX direction before committing to a plan.**

This is the most common source of wasted planning effort: the agent picks one UX interpretation, writes a full plan around it, and the engineer redirects to a different approach. A 30-second question saves a full plan-and-pivot cycle.

> **Example:** An issue says "one-click deploy flow from the catalog." This could mean:
> - A dedicated deploy route opened from the catalog card, OR
> - An app picker added to the existing create form that the catalog deep-links into.
>
> Ask: "Should the deploy flow be a dedicated page launched from the catalog, or should the catalog app picker live inside the existing pod create form?" — then plan around the answer.

If the issue is unambiguous about UX, skip this step.

### 2b: Create the Planning Document

Create a markdown file at the correct location:

| Task type | Path |
|-----------|------|
| Standalone task (no epic) | `docs/beads/fluxvale-<id>.md` |
| Task within an epic | `docs/beads/fluxvale-<epic>/fluxvale-<id>.md` |

**Epic directory rule:** If a task or subtask belongs to a specific epic (e.g., `fluxvale-m71`), its planning document MUST be placed inside the epic directory (e.g., `docs/beads/fluxvale-m71/fluxvale-m71.3.md`). This keeps all related work grouped together and makes the `docs/beads/` directory navigable at scale.

**Example:**
```bash
# For task m71.3 within epic m71
cat > docs/beads/fluxvale-m71/fluxvale-m71.3.md << 'EOF'
# beads Task: m71.3 — fail2ban

## Goal
Create an Ansible role that configures fail2ban for SSH brute-force protection.

## Context
This is Task 2.1d of the Server Provisioning epic (m71). It follows SSH hardening (m71.4) and UFW (m71.2), and precedes k3s installation (m71.5).

## Decisions

- **Separate role**: Following the pattern of m71.1, m71.2, m71.4.
- **SSH jail only**: Scope limited to brute-force protection.
- **Backend**: systemd (Debian 12 default).
- **Ban action**: iptables-multiport (works with UFW).
- **Defaults**: maxretry=3, findtime=600, bantime=3600.

## References
- Parent epic: fluxvale-m71
- Precedes: fluxvale-m71.5
- Related: fluxvale-m71.1, fluxvale-m71.2, fluxvale-m71.4
- fail2ban docs: https://www.fail2ban.org/wiki/index.php/Main_Page

## Validation

_To be completed after implementation._

## Completion

- **Status:** In Progress
- **Claimed at:** YYYY-MM-DD
EOF
```

## Required Sections

Every planning document MUST include these sections:

### Goal
One sentence describing what this task achieves.

> Good: "Create an Ansible role that configures fail2ban for SSH brute-force protection."
> Bad: "Work on fail2ban."

### Context
Why this task exists, what problem it solves, where it fits in the roadmap.

- What epic or larger goal does this belong to?
- What tasks precede or follow this one?
- What are the key technical constraints?

### Decisions
Any architectural or design decisions made **during planning** (before coding).

- Technology choices
- Scope boundaries (what's IN and what's OUT)
- Integration points with existing code
- Default values or configuration choices

It's okay if this section starts sparse — you will add to it as implementation reveals new decisions.

### References
Links to relevant code, PRs, documentation, or other beads issues.

### Validation
How you will verify this work is correct.

- Test commands
- Expected output
- Manual verification steps
- CI checks that must pass

If you don't know the validation steps yet, write "_To be determined during implementation._"

### Completion
Status tracking:

```markdown
## Completion

- **Status:** In Progress
- **Claimed at:** YYYY-MM-DD
- **Closed at:** YYYY-MM-DD
- **Merged via:** PR #XX
- **Outcome:** One-line summary of what was delivered
```

## Step 3: Present the Plan to the User

After creating the document, **show the user a summary of the plan** — not the full raw markdown unless they ask for it.

**What to present:**
1. The **Goal** (1 sentence)
2. The **Decisions** section — this is what the user is most likely to disagree with
3. Any open questions or unknowns

**Example presentation:**
> Here's the plan for fail2ban (fluxvale-m71.3):
>
> **Goal:** Create an Ansible role that configures fail2ban for SSH brute-force protection.
>
> **Key decisions:**
> - SSH jail only (no HTTP/HTTPS jails — post-launch scope)
> - maxretry=3, findtime=600s, bantime=3600s
> - systemd backend (Debian 12 default)
> - iptables-multiport ban action (integrates with existing UFW)
>
> **Open question:** Should we also whitelist the engineer's home IP to prevent accidental self-lockout?

## Step 4: Wait for an Explicit Approval Signal

**Do NOT proceed to implementation until the engineer gives an explicit go-signal.** This is a separate, deliberate gate — it is NOT satisfied by the engineer answering a design question or reacting positively to the plan. The most common mistake is treating an answer to a Decisions question as approval to start coding. It is not.

Acceptable go-signals (mirror the `pr-approval` skill's standard):
- "begin", "start coding", "proceed", "plan approved", "go ahead and start", "yes please get started"

What does **NOT** count as approval:
- Answering a Decisions question ("we should only use App", "use Postgres")
- A positive reaction with no action verb ("looks good", "interesting", "makes sense")
- Silence, or a follow-up question

If the plan changes during discussion (new Decisions, scope adjustment), **re-require** an explicit go-signal before coding — an earlier signal does not carry over a plan change.

The engineer may:
- Approve the plan as-is → Proceed to Step 5
- Request changes → Update the doc, go back to Step 3, then re-confirm approval
- Add constraints → Update Decisions, then re-confirm approval
- Ask follow-up questions → Answer, then re-confirm approval

When in doubt about whether you have approval, **ask**: "That answers the design question — do I have the go-ahead to start implementing?"

**If the engineer explicitly says "skip planning, just do it"** → Document that decision in the planning doc under Decisions (`- **Planning waived:** User requested immediate implementation.`) and proceed.

## Step 5: Update the Doc During Implementation

As you build, update the planning document with new information:

- Add new decisions as you make them
- Fill in the Validation section once you know how to test
- Update Completion status when done

**The planning doc is a living document.** It should reflect the final state of the implementation, not just the initial plan.

## Step 6: Finalize on Completion

When the task is done, ensure the doc is complete:

- All Decisions documented
- Validation section filled with actual results
- Completion block updated with closed date, PR number, and outcome

## One-Line Usage

To trigger this skill:
```
Let's plan this first
```

Or simply claim an issue and the skill will guide you:
```bash
bd update <id> --claim
```

## Edge Cases

### The user says "just start coding"
Respect the user's authority, but capture the plan retroactively:
1. Create the planning document with what you know
2. Add a Decision: `User requested immediate implementation; plan captured retroactively`
3. Proceed with implementation
4. Fill in Validation and Completion as you go

### The task is tiny (one-liner)
Even small tasks benefit from a minimal plan. Create a concise doc:
```markdown
# beads Task: xxx — One-line fix

## Goal
Fix typo in error message.

## Context
Part of fluxvale-yyy.

## Decisions
- Direct edit, no tests needed (typo only)

## Validation
- Visual confirmation in UI

## Completion
- **Status:** In Progress
```

### Multiple related tasks
If you're starting several tasks at once, create planning docs in parallel using subagents, then present them together.

## Verification Checklist

Before writing code, confirm:
- [ ] Beads issue claimed (`bd update <id> --claim`)
- [ ] Planning document exists in `docs/beads/`
- [ ] Document has Goal, Context, Decisions, References, Validation, Completion sections
- [ ] User has seen the plan and given an **explicit go-signal** to implement (not just answered a design question) — or waived planning
- [ ] Worktree created off `origin/main` (see `worktree-workflow` skill); not working in the main working copy
- [ ] **Live server execution flagged** — If the plan involves executing commands on a remote/live server (Ansible, Terraform, kubectl against real infrastructure), add a Decision note: `⚠️ Live server execution required — must ask for permission before applying (see AGENTS.md Live Server Execution Rule)`. This ensures the agent does not silently proceed to real execution later.
