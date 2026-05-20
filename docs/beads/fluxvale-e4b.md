# beads Task: e4b — Add automated code review to quality-gate skill

## Goal

Add Step 9 (Automated Code Review) to the quality-gate skill so that after CI checks pass, a read-only subagent reviews the PR diff for logic errors, security issues, and maintainability problems before handing off to the engineer.

## Context

The quality-gate skill previously ended at Step 8 (CI checks) and then handed off directly to the engineer. Automated gates (lint, tests, coverage) catch syntax and test issues but cannot catch logic errors, security vulnerabilities, or maintainability problems. Adding an automated code review step bridges this gap.

## Decisions

- **One-shot review (not a loop)** — to avoid cost/context bloat; max one fix round
- **Read-only subagent** — `explore` type with Read/Grep/Glob only, no Write/Edit
- **Haiku model** — fast and low-cost for single-pass review
- **Handoff with feedback** — if issues remain after one fix round, engineer sees the subagent's feedback
- **Separate `auto-review` skill (Option C)** — deferred to a follow-up PR for deeper multi-iteration reviews

## References

- File: `.agents/skills/quality-gate/SKILL.md`
- Parent skill: `quality-gate`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-20
- **Merged via:** PR #51
- **Outcome:** Added Step 9 (Automated Code Review) and Step 10 (Engineer Handoff) to the quality-gate skill. Updated decision tree, Go/No-Go rules, and skill description.
