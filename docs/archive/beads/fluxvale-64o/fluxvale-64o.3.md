# beads Task: 64o.3 — Closeout: runbook + AGENTS.md verification section

## Goal

Close out the epic: document what shipped, record what was deferred (and why), update AGENTS.md with a "Verification" section, and create follow-up beads issues for any deferred items so nothing is lost.

## Context

Phase-3 closeout for the Dev Verification Automation epic (`fluxvale-64o`). Depends on all other sub-tasks (`64o.4` spike + `64o.5`/`64o.6`/`64o.8`/`64o.1`/`64o.2`/`64o.7`). Runs once the implemented items are merged and the deferred/rejected items are decided.

## Decisions

- **AGENTS.md update:** Add a "Verification" subsection (under the existing CI/CD section or a new "Review Aids" subsection) listing each shipped verification aid and how to use/consume it.
- **Deferred items:** Each gets a follow-up beads issue tagged for post-launch, linked from this doc's status table.
- **Epic doc finalized:** Sub-task breakdown table updated with actual outcomes; Completion block filled.

## Scope Boundaries

- **In:** Docs + AGENTS.md + follow-up issues.
- **Out:** Any new verification tooling.

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4`, `64o.5`, `64o.6`, `64o.8`, `64o.1`, `64o.2`, `64o.7`
- AGENTS.md: repo root

## Validation

- AGENTS.md "Verification" section exists and is accurate.
- Deferred items have open follow-up beads issues.
- Epic doc's Completion block is filled; sub-task table reflects final outcomes.

## Completion

- **Status:** Planning
- **Claimed at:** —
