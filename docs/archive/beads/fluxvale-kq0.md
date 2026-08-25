# beads Task: kq0 — Create TypeScript/React/Vite Code Review Skill

## Goal
Create a specialized code review skill for TypeScript, React 19, and Vite frontend code.

## Context
This is the third of 11 tech-specific review skills (Option C). It focuses on frontend-specific patterns not covered by backend review skills.

## Decisions

- **Skill location**: `.agents/skills/review-typescript-react-vite/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when apps/web/ files change
- **Review scope**: TypeScript types, React components/hooks, TanStack Query, API client, Tailwind CSS, testing, Vite config, performance, accessibility
- **Fix suggestions included**: Yes, with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Related: review-elixir-phoenix, review-ash-framework
- React docs: https://react.dev/
- TanStack Query docs: https://tanstack.com/query/latest

## Validation

- Skill file created at `.agents/skills/review-typescript-react-vite/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for TypeScript, React, and Vite
- Includes fix suggestions with code examples

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-20
