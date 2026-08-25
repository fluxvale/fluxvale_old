# beads Task: pxt — Create Ash Framework Code Review Skill

## Goal
Create a specialized code review skill for Ash Framework resources, domains, changes, validations, policies, and JSON:API configurations.

## Context
This is the second of 11 tech-specific review skills (Option C). It focuses on Ash-specific patterns that are not covered by the general Elixir/Phoenix review skill.

## Decisions

- **Skill location**: `.agents/skills/review-ash-framework/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when Ash-related files change
- **Review scope**: Resource structure, actions, attributes, relationships, policies, validations, changes, JSON:API, authentication, identities, calculations
- **Fix suggestions included**: Yes, with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Related: review-elixir-phoenix skill
- Related future skills: review-typescript-react, review-ansible, review-kubernetes, review-opentofu, review-docker, review-github-actions, review-postgresql, review-traefik, review-fluxcd
- Ash docs: https://hexdocs.pm/ash/

## Validation

- Skill file created at `.agents/skills/review-ash-framework/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for Ash Framework
- Includes fix suggestions with code examples

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-20
