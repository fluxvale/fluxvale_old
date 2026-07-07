# beads Task: hc9 — AGENTS.md: regenerate types.ts from a clean build

## Goal
Document the non-deterministic OpenAPI schema generation and the clean-build requirement so agents regenerate types.ts correctly the first time.

## Context
Non-JSON:API resources reachable from the router emit anonymous `""` schemas whose contents differ between stale and clean builds. Agents producing types.ts from a stale `_build` got results that disagreed with CI.

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-07
- **Merged via:** PR #253
- **Outcome:** Root AGENTS.md "Type Generation Workflow" expanded with clean-build, non-deterministic `""` schema, and reachability notes. Quality-gate skill Step 3 adds a post-gate checklist prompt for types.ts regeneration.
