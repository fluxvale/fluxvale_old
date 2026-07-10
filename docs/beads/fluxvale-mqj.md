# beads Task: mqj — quality-gate: use --body-file for gh pr create

## Goal
Prevent bash backtick mangling in PR bodies by standardizing on heredoc/body-file pattern.

## Context
Retro finding from ozu.1 session (PR #275). `gh pr create --body "..."` with backticks causes bash command substitution, stripping content.

## Decisions
- Fix-layer: skill (quality-gate) + AGENTS.md
- Remove `--body "..."` shorthand examples; keep only heredoc pattern
- Add warning about backtick interpretation

## Validation
The quality-gate SKILL.md shows only the safe pattern.

## Completion

- **Status:** Closed
- **Closed at:** 2026-07-10
- **Merged via:** PR #278 — https://github.com/fluxvale/fluxvale/pull/278
- **Outcome:** Replaced `--body "..."` shorthand with `--body-file - <<'EOF'` heredoc pattern in quality-gate SKILL.md + AGENTS.md. Added warning about bash backtick interpretation.
