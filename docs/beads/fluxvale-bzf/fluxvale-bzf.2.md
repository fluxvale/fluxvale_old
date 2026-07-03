# fluxvale-bzf.2 — Welcome credits on signup

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1`

## Goal
Grant welcome credits to new users automatically on signup.

## Context
Hook into Authentik OIDC registration (`register_with_authentik` upsert on `user.ex`). Amount configurable (config/env), not hardcoded. Must be idempotent — re-authenticating an existing user must not re-grant.

## Scope
- Welcome-credit action wired to **first-insert** (not re-upsert) detection.
- Configurable welcome amount (config key + env).
- `CreditTransaction` with reason `welcome`; audit.
- Tests: new user credited once; existing user re-auth → no double-grant.

## Validation
- New signup → wallet credited exactly once with configured amount.

## References
- Foundation `bzf.1`; `identity/resources/user.ex` (`register_with_authentik`).

## Completion
- [ ] _to be filled on completion_
