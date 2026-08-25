# beads Task: hxo — Create Elixir/Phoenix Code Review Skill

## Goal
Create a specialized code review skill for Elixir and Phoenix code that checks for idiomatic patterns, performance issues, security concerns, and Phoenix-specific conventions.

## Context
This is the first of 11 tech-specific review skills (Option C). The quality-gate skill currently has a generic automated review step (Step 9) that uses a read-only subagent for a single-pass review. We want to replace or augment this with deep, tech-specific review skills that know the conventions of each technology stack we use.

This skill will be callable from the quality-gate skill's Step 9 when changes are detected in `apps/platform/`.

## Decisions

- **Skill location**: `.agents/skills/review-elixir-phoenix/SKILL.md`
- **Callable from quality-gate**: The skill will be invoked as a subagent task from Step 9 when `apps/platform/**` files change
- **Review scope**: Elixir language idioms, Phoenix framework patterns, Ash integration points, Ecto queries, GenServer patterns, supervision trees
- **Fix suggestions included**: Yes, the skill will provide specific fix suggestions with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency, but the skill itself contains the deep domain knowledge
- **One-shot with max one fix round**: Follows the same pattern as quality-gate Step 9

## References
- Parent: Option C from fluxvale-e4b (automated code review)
- Related: quality-gate skill (Step 9)
- Related future skills: review-ash, review-typescript-react, review-ansible, review-kubernetes, review-opentofu, review-docker, review-github-actions, review-postgresql, review-traefik, review-fluxcd
- Phoenix guides: https://hexdocs.pm/phoenix/
- Elixir style guide: https://github.com/christopheradams/elixir_style_guide

## Validation

- Skill file created at `.agents/skills/review-elixir-phoenix/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for Elixir and Phoenix
- Includes fix suggestions with code examples

## Completion

- **Status:** Complete
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #52
- **Outcome:** Created `.agents/skills/review-elixir-phoenix/SKILL.md` with comprehensive review checklist covering language idioms, Phoenix conventions, Ash integration, Ecto/DB, OTP, testing, security, and performance
