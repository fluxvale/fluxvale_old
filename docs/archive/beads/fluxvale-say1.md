# beads Task: say1 (+ rirs, mu57) — 64o.8 retro process fixes (bundled)

## Goal

Ship the three durable fixes from the fluxvale-64o.8 session retro (PR #329) in a single `pm/` PR — all documentation/skill edits, no application code.

## Context

These were filed by the `session-retrospective` run after PR #329 merged. Each cites concrete evidence from that session. Bundled because all are small doc/skill edits (<6 files) sharing the "process quality" theme; no code coupling.

## Scope (one PR, three issues)

- **fluxvale-say1 (P2):** the agent `gh` token lacks the `workflow` scope, so PRs touching `.github/workflows/**` can't be self-merged.
  - **AGENTS.md** (root, CI/CD section): note the limitation + `gh auth refresh -h github.com -s workflow` remedy / UI-merge fallback.
  - **pr-approval SKILL.md** (Step 6 merge): note that workflow-touching PRs need the `workflow` scope; check `gh auth status`; don't poll `--auto` (it can't enable).
- **fluxvale-rirs (P3):** the undocumented `user-attachments` upload endpoint rejects installation tokens (`GITHUB_TOKEN` → HTTP 404); inlining images/video into PR bodies needs a PAT.
  - **AGENTS.md** (root, CI/CD section): "GitHub Actions automation gotchas" note.
- **fluxvale-mu57 (P3):** a green job conclusion can hide a failed `continue-on-error` step.
  - **quality-gate SKILL.md** (Step 9): verify the step's real `outcome`, not just the job `conclusion`.

## Decisions

- **Bundle in one `pm/` PR:** docs/skills only (no compiled/tested code) → quality-gate decision tree routes to `pm/` branch + Steps 5/6 only (no lint/test/coverage).
- **One planning doc** under the primary issue (`say1`, the P2); rirs + mu57 closed by the same PR.
- No live server execution; no app code.

## References

- Retro source: PR #329 (fluxvale-64o.8)
- Issues: fluxvale-say1, fluxvale-rirs, fluxvale-mu57

## Validation

- Root AGENTS.md has a "GitHub Actions automation gotchas" note covering both the workflow-scope merge limit and the user-attachments PAT requirement.
- pr-approval and quality-gate SKILL.md carry their respective notes.
- CI green on the PR (expected light: docs/skills only trigger no app gates).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Closed at:** 2026-08-06
- **Merged via:** PR #333
- **Outcome:** Documented the three 64o.8 retro fixes — AGENTS.md "GitHub Actions automation gotchas" (workflow-scope self-merge limit + user-attachments PAT requirement), pr-approval Step 6 workflow-scope note, quality-gate Step 9 continue-on-error outcome-verification note. Closes fluxvale-say1, fluxvale-rirs, fluxvale-mu57.
