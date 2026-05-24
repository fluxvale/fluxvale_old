# beads Task: wg2.2 — Integrate FlagSmith with Phoenix API

## Goal
Integrate FlagSmith with the Phoenix backend so feature flags can be evaluated server-side and served to the React frontend.

## Context
Part of epic fluxvale-wg2 (Transition to trunk-based development with FlagSmith).

## Decisions

- **REST API approach** (not Elixir SDK) — simpler, no dependency on community SDK quality
- **Cache flag state in ETS** — avoid repeated API calls to FlagSmith
- **Refresh on demand** — or on a timer, not on every request

## Implementation Plan

1. **HTTP client module** (`FluxVale.Features.FlagSmithClient`)
   - Calls FlagSmith REST API
   - Handles authentication (API key)
   - Parses response
   
2. **Cache module** (`FluxVale.Features.Cache`)
   - ETS table for flag state
   - TTL-based expiration
   - Refresh mechanism
   
3. **Public API** (`FluxVale.Features`)
   - `enabled?(:feature_name)` — returns boolean
   - `all()` — returns all flags (for React consumption)
   
4. **HTTP endpoint** (`GET /api/features`)
   - Returns JSON array of flags
   - Used by React at app boot

## Validation

- [ ] Phoenix can fetch flags from FlagSmith API
- [ ] Flags are cached in ETS
- [ ] `GET /api/features` returns correct flag state
- [ ] Flag changes in FlagSmith UI reflect after cache refresh
- [ ] Tests for feature flag module

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** PR #
- **Outcome:** 
