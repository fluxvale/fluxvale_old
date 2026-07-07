# beads Task: nud — session-retrospective skill

## Goal
Create a reusable skill (`.agents/skills/session-retrospective/SKILL.md`) that codifies the post-session friction-review workflow we performed ad-hoc for fluxvale-0ol, so any agent can trigger it after a session or PR without bespoke prompting.

## Context
During fluxvale-0ol (PR #247) we distilled six process/tooling gaps from the i2q.4 session (PR #242) into durable fixes across CI, AGENTS.md, and three skills. That exercise was valuable but entirely ad-hoc — it only happened because the engineer explicitly asked "look at the gaps in our session." Without a skill, the next session's friction either goes un-captured or requires the same bespoke prompt.

This skill is the "process quality" companion to `quality-gate` (which validates a session's *output*). Where `quality-gate` asks "did the code pass?", `session-retrospective` asks "what friction did we hit, and what durable change prevents it next time?"

## Decisions

- **Name:** `session-retrospective`.
- **Location:** `.agents/skills/session-retrospective/SKILL.md`.
- **Trigger phrases:** "review the session for gaps", "let's do a retro", "what friction did we hit", "what should we have caught", after a PR merges or a session wraps.
- **Output contract:** each gap becomes a beads issue carrying (a) concrete evidence of the friction (the moment it happened — a gap without evidence is a complaint, not a fix), (b) the fix-layer it belongs to, (c) a proposed fix, and (d) how to validate the fix would have prevented the friction.
- **Fix-layer taxonomy:** skill doc (`.agents/skills/`) = workflow/process gap; AGENTS.md (root or app) = knowledge/runbook gap; CI (`.github/workflows/`) = flaky/misconfigured automation; code = actual bug or missing feature.
- **Scope rule:** one beads issue per coherent batch of related gaps; if gaps span many independent layers (5+), propose an epic via `create-epic` before filing. Don't gold-plate: one-off friction gets a note in the retro summary, not a process change — only *recurring* friction earns a durable fix.
- **Freshness principle:** run the retro while the session is fresh (same day). A retro done a day later loses the detail that makes the fix precise.
- **Relationship to other skills:** companion to `quality-gate`; each filed fix uses `task-planning` + `worktree-workflow` + `quality-gate` as normal.
- **Canonical example:** fluxvale-0ol (PR #247) is the reference retro — its six gaps (CI PLT cache key, ash.codegen drift runbook, coverage invocation, test-DB quickstart, multi-PR skill handling, PR-state amnesia) map cleanly onto the fix-layer taxonomy and are cited in the skill body.
- **AGENTS.md registration:** add the skill to the root `AGENTS.md` skill table and the `<available_skills>` mental model, with a one-line purpose.

## References
- Reference retro: fluxvale-0ol (PR #247, merged `be66186`)
- Session that surfaced the gaps: fluxvale-i2q.4 (PR #242)
- Related skills: `quality-gate`, `task-planning`, `worktree-workflow`, `create-epic`
- Skill format conventions: `.agents/skills/{task-planning,quality-gate,branch-hygiene}/SKILL.md`

## Validation
- `.agents/skills/session-retrospective/SKILL.md` exists, parses as valid markdown, and follows the frontmatter + section format of existing skills.
- Root `AGENTS.md` skill table includes a row for `session-retrospective`.
- A dry-run walk-through: reading the skill cold, an agent would know (1) when to activate, (2) what input it needs, (3) the step-by-step workflow, (4) what the output looks like.
- CI green on the PR (docs/skill-only change → Step 5 + Step 6 of quality-gate).

## Completion

- **Status:** In Progress — PR #249 open
- **Claimed at:** 2026-07-07
- **PR:** https://github.com/fluxvale/fluxvale/pull/249
- **Closed at:**
- **Merged via:**
- **Outcome:**
