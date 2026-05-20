# beads Task: 4zw — Create PostgreSQL Code Review Skill

## Goal
Create a specialized code review skill for PostgreSQL schemas, migrations, and queries.

## Context
This is the ninth of 11 tech-specific review skills (Option C).

## Decisions

- **Skill location**: `.agents/skills/review-postgresql/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when migration files change
- **Review scope**: Migrations, schema design, queries, indexing, security
- **Fix suggestions included**: Yes, with code examples
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- PostgreSQL docs: https://www.postgresql.org/docs/

## Validation

- Skill file created at `.agents/skills/review-postgresql/SKILL.md`
- Contains specific review checklists for PostgreSQL

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #63
- **Outcome:** Created `.agents/skills/review-postgresql/SKILL.md` with comprehensive review checklist for PostgreSQL
