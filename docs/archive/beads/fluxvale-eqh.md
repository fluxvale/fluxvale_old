# beads Epic: eqh — PAT/API-key management dashboard UI (CLI era)

## Goal

Product-facing dashboard UI for users to create/list/revoke their own API keys/PATs (for use in the CLI and external integrations).

## Context

**Deferred until the CLI app ships** (post-MVP/MLP, which is web-only for now). The PAT auth backend (`fluxvale-vk7`) ships first and mints tokens via a release task; this epic adds the self-service UI on top once real users need to manage keys without operator intervention.

## Why deferred

- The only consumer of PATs before the CLI is internal (Bruno/CI), which is served by the release-task minting path.
- Building a polished self-service UI for a feature with zero end-user consumers yet is premature product work.
- Putting PAT management in Phoenix LiveDashboard was considered and rejected: LiveDashboard is dev-only in this repo (gated on `dev_routes`) and is an all-or-nothing *operator* tool with no per-user row-level auth — wrong audience and wrong auth model for a user-scoped feature.

## Scope

Deferred — do not start until the CLI app is in flight. Likely children: backend PAT list/revoke JSON:API endpoints (issue/revoke come from `fluxvale-vk7`); `apps/web` settings UI for key management; token metadata (last-used, name, created).

## References

- Builds on: `fluxvale-vk7` (PAT auth backend)
- Consumer: the future CLI epic (`fluxvale-x9c` Phase 5 DevEx)

## Completion

- **Status:** Deferred (post-MVP / CLI era)
