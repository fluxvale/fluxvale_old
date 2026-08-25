---
name: session-retrospective
description: Guides a post-session friction review — scans the just-finished session for process/tooling gaps (CI flakes, missing runbooks, skills that assumed the wrong shape, PR-state amnesia), buckets each by fix-layer, files GitHub issues, and ships durable fixes. The process-quality companion to quality-gate.
when_to_use: Activate after a PR merges or a session wraps, or when the user says "review the session for gaps", "let's do a retro", "what friction did we hit", "what should we have caught", "what did we learn from this session".
---

# Session Retrospective

This skill turns the friction of a just-finished session into **durable fixes** so the same pain never recurs. It is the process-quality companion to `quality-gate`: where `quality-gate` asks "did the code pass?", `session-retrospective` asks "what slowed us down, and what permanent change prevents it next time?"

A retro performed from memory the next day loses the detail that makes a fix precise. **Run it while the session is fresh** — ideally the same day, right after the PR merges or the session wraps.

## When to Use

Activate this skill whenever:

- A PR just merged and the session is wrapping up
- The user says "review the session for gaps", "let's do a retro", "what friction did we hit", "what should we have caught", or "what did we learn"
- You notice during a session that you hit the same friction twice (don't wait for the end — surface it then)
- The engineer asks "is there anything we should fix so this doesn't happen again?"

**Proactive loading:** If a session is clearly ending (PR merged, work handed off) and this skill has not run, offer to run it rather than waiting for an explicit trigger.

## Core Principle: Evidence Over Complaints

A friction point without **concrete evidence** is a complaint, not an actionable fix. Every gap you surface must cite the exact moment it happened:

> **Good:** "The dialyzer PLT cache was keyed on the major OTP version only, so a runner patch bump served a stale PLT and CI failed with `Old PLT file` on PR #242 — unblocked only by manually deleting the Actions cache."
>
> **Bad:** "Dialyzer is flaky."

The evidence tells you *where* the fix lives and *how* to validate it. If you cannot recall the specific moment, the friction was probably not severe enough to fix.

**Only recurring friction earns a durable fix.** One-off friction (a transient network blip, a fluke that never repeated) gets a line in the retro summary and nothing more. Gold-plating process around one-off events is how teams accumulate ceremony that slows everyone down.

## Step 1: Recall the Friction Points

Walk back through the session and collect everything that cost time or caused confusion. Productive prompts:

- What did I have to do **manually** that should have been automated? (e.g., deleting a CI cache by hand)
- What did I **not know** that an AGENTS.md note would have given me? (e.g., `ash.codegen` re-detects the pods nullable drift every run)
- What did a **skill get wrong** about the shape of the work? (e.g., `quality-gate` assumed one PR per task, but this was PR 1 of 2)
- What did I **lose track of** across the long context? (e.g., forgetting a PR had already been opened)
- What **CI failure** was real (not a flake) and pointed at a config gap?

Record each as a one-liner with its evidence. Don't filter yet — Step 2 sorts them.

## Step 2: Classify Each — Recurring or One-Off?

For every friction point, ask: **"Is this likely to happen again, or was it a fluke?"**

- **Recurring / structural** → it will bite the next agent or the next session. Earns a durable fix (Step 3+).
- **One-off / transient** → log it in the retro summary and move on. Do not build process around it.

When uncertain, default to one-off. You can always promote it later if it recurs — but you can't easily un-build ceremony.

## Step 3: Bucket Each Recurring Gap by Fix-Layer

Route each recurring gap to the layer where the fix lives:

| Fix-layer | Location | The gap smells like… |
| --------- | -------- | -------------------- |
| **Skill doc** | `.agents/skills/*/SKILL.md` | A workflow assumed the wrong shape (e.g. one-PR-per-task), or a step was missing from a checklist |
| **AGENTS.md** | root or `apps/*/AGENTS.md` | Knowledge the agent didn't have: a recurring codegen quirk, a non-obvious command invocation, a local-setup requirement |
| **CI** | `.github/workflows/*` | A cache key, a missing validation, a gate that didn't fire, automation that flaked on a real config mismatch |
| **Code** | `apps/*/lib`, `apps/*/src`, `infra/*` | An actual bug, missing feature, or missing test that the session exposed |

A single friction can map to multiple layers (e.g. a CI flake + the runbook note that explains why). File each layer's fix as its own concern within the same GitHub issue if they must land together, or separate issues if they're independent.

## Step 4: Scope and File GitHub Issues

**One issue per coherent batch of related gaps.** Gaps that share a theme (e.g. "the CI cache keys were all wrong in the same way") are one issue; gaps that are independent (e.g. "CI cache key" vs "missing test-DB quickstart" vs "skill multi-PR handling") are separate issues even if discovered together.

**Epic threshold:** if the retro surfaces **5+ independent gaps** spanning many layers, propose an epic via `create-epic` before filing individual issues — and **stop for confirmation** on the breakdown. A sprawling retro is a sign the session hit systemic friction worth tracking as a unit.

For each issue, the description must carry the four-part output contract (below). Create them with `gh issue create`, then present the list to the engineer before starting implementation — the retro *produces* the work list; it does not auto-execute it.

## Step 5: Ship the Fixes

Each filed issue follows the normal workflow — there is nothing special about retro-spawned work:

1. `worktree-workflow` — branch off `origin/main`
2. `task-planning` — plan comment on the issue (which may be brief for a one-line fix)
3. Implement
4. `quality-gate` — validate, push, PR
5. Wait for CI, merge

Work them in priority order. If the engineer wants to defer some to another session or another agent, leave them open on the board's Backlog — they'll surface in `gh issue list`.

## Step 6: Validate the Fix Would Have Prevented the Friction

Before declaring a fix done, state explicitly: **"If this fix had been in place during the original session, the friction would not have occurred."** If you can't honestly say that, the fix is incomplete or mis-targeted.

Example: the i2q.4 dialyzer failure → fix keys the PLT cache on the resolved full OTP version. Validation: the PR's own CI rebuilt a fresh PLT under the new key and passed dialyzer (7m52s on first run, cached thereafter). That is direct evidence the fix addresses the root cause.

## Output Contract

Every retro produces:

1. **A friction log** — each gap with its concrete evidence (the moment it happened).
2. **A classification** — recurring vs one-off, with one-offs noted and dropped.
3. **Zero or more GitHub issues**, each containing:
   - **Evidence:** the specific moment the friction occurred
   - **Fix-layer:** skill / AGENTS.md / CI / code
   - **Proposed fix:** concrete and targeted
   - **Validation:** how to confirm the fix would have prevented the friction
4. **A one-line retro summary** delivered to the engineer: "N friction points found; M recurring → filed as issues #X, #Y, #Z; K one-offs noted."

If the retro finds **zero** recurring friction, say so explicitly — a clean session is valuable information too.

## Canonical Example: fluxvale-0ol

The reference retro is fluxvale-0ol (PR #247; beads-era ID — the archived record lives in `docs/archive/beads/`), which distilled six gaps from the i2q.4 session (PR #242) into durable fixes. They map cleanly onto the fix-layer taxonomy:

| Gap | Fix-layer | Fix |
| --- | --------- | --- |
| Dialyzer PLT cache keyed on major OTP version → stale PLT on patch bump | CI | Key cache on `steps.setup-beam.outputs.{elixir,otp}-version` |
| `ash.codegen` re-detects pods nullable drift every run, no runbook | AGENTS.md (platform) | "The pods nullable drift recurs on EVERY ash.codegen run" subsection |
| Bare `mix coveralls.json` intermittently errors; ~0.1% coverage variance | Skill (`quality-gate`) | Step 3 warning box + Step 4 invocation rules |
| No quickstart for the local test Postgres | AGENTS.md (root) | "Local test database" docker one-liner |
| Skills assumed one-PR-per-task; PR #242 was PR 1 of 2 | Skill (`pr-approval`, `quality-gate`) | Multi-PR partial-delivery handling |
| Agent lost memory of having opened PR #242 | Skill (`quality-gate`, `worktree-workflow`) + AGENTS.md | "Verify PR state from tooling, never memory" + Agent State Discipline |

fluxvale-0ol was performed ad-hoc because no skill existed. This skill exists precisely so the next retro runs on autopilot.

## Anti-Patterns

- **Vague friction.** "Tests are slow" is not actionable. "The platform test suite ran 2 min longer than main because the pods factory creates 12 records where 2 suffice" is.
- **Gold-plating.** Building a new skill, a CI gate, and an AGENTS.md section around a one-time network blip. Default to one-off.
- **Bundling unrelated gaps.** Five independent gaps crammed into one mega-PR because they were "all from the same retro." Relatedness is a reason to *sequence* PRs, not bundle them — see `task-planning` Step 0a.
- **Filing issues without evidence.** An issue whose description is "improve the dev loop" will rot in the backlog. Cite the moment.
- **Skipping validation.** Shipping a fix without confirming it would have prevented the original friction. A fix that doesn't address the root cause is wasted work.

## One-Line Usage

To trigger a retro:
```
Let's review the session for gaps
```
Or, after a merge:
```
What friction did we hit this session?
```

## Relationship to Other Skills

- **`quality-gate`** — runs *before/during* merge to validate output. `session-retrospective` runs *after* merge to improve the process.
- **`task-planning`** — each retro-spawned fix gets a planning doc as normal.
- **`create-epic`** — invoked when a retro surfaces 5+ systemic gaps across layers.
- **`worktree-workflow`** + **`pr-approval`** — standard shipping path for each fix.
