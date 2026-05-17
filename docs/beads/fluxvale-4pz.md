# Add precommit agent skill for quality gates and workflow enforcement

**Beads ID:** `fluxvale-4pz`  
**Date:** May 17, 2026  
**Status:** In Progress  
**Priority:** P1

## Goal

Create a shared agent skill that enforces a complete pre-commit/pre-push quality checklist for the FluxVale monorepo. The skill ensures every engineer (human or AI) follows the same workflow before committing code.

## Context

The FluxVale monorepo has multiple apps (Platform/Elixir, Web/React, Infra/OpenTofu) with different quality gates. Engineers were committing without running linters, checking coverage, or syncing beads status. This skill codifies the workflow into a version-controlled, shareable asset.

## Decisions

### 1. Skill Location
- Stored in `.agents/skills/precommit/SKILL.md` within the repo
- Symlinked to `~/.claude/skills/precommit/` for Claude Code discovery
- Versioned alongside the code it governs

### 2. Coverage Policy: Zero Tolerance
- Any drop > 0% blocks the commit
- Defensive/unreachable code may use coverage ignores **only after explicit engineer approval**
- Platform uses `excoveralls.json`, Web uses `coverage-final.json`

### 3. Tooling: Rust-Based Precommit Guard
- Chose Rust for the precommit guard script over Python/Node.js
- Rust is already planned for the future CLI client, so this establishes the toolchain
- Script lives at `.agents/skills/precommit/scripts/precommit-guard/`
- Added `rust = "1.85.0"` to `mise.toml` for version management
- Script handles coverage extraction, baseline comparison, and report generation

### 5. Beads Integration
- Every unit of work MUST have a beads issue before coding starts
- Branch names use the beads ID plus a short description (e.g., `435-add-precommit-agent-skill`)
- Every beads issue MUST have a doc in `docs/beads/`

### 6. Automatic Push & PR
- Agent automatically pushes the branch and creates a PR when all quality gates pass
- No explicit engineer approval required — the precommit guard is the gate
- PRs created via `gh pr create` with normal descriptive titles (not conventional commits)
- Any follow-up changes are added as new commits in the same PR

### 7. Wait for CI Checks
- Agent uses `gh pr checks` to poll until all GitHub Actions checks pass
- If checks fail, agent fixes locally, commits, pushes, and waits again
- Agent only informs the engineer that work is ready for review after CI is green
- The engineer will explicitly tell the agent when the task is accomplished
- This is the ultimate signal that the code is ready for review

### 8. Commit Message Style
- Normal descriptive messages, not conventional commits
- Present tense, no prefixes like `feat:`, `fix:`, `docs:`
- Examples: `Add Pod Management UI`, `Fix magic link authentication`

## Reference

- Skill file: `.agents/skills/precommit/SKILL.md`
- Updated root docs: `AGENTS.md`
- Beads docs directory: `docs/beads/`
- CI workflows: `.github/workflows/ci.yml`, `platform-ci.yml`, `web-ci.yml`
