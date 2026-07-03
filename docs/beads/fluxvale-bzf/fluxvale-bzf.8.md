# fluxvale-bzf.8 — Closeout: billing E2E on staging + docs

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-bzf` · **Depends on:** `bzf.2`–`bzf.7`

## Goal
End-to-end billing verification on staging and documentation, confirming the credit-billing loop works.

## Scope
- Staging E2E: signup → welcome credits → deploy pod → meter usage over time → balance decremented → buy credits (Dodo sandbox) → balance restored → invoice generated / receipt emailed.
- Configure realistic rate table for staging.
- Document the billing model + rate config in AGENTS.md / docs.

## Validation
- Full loop runs cleanly on staging; docs updated; epic eligible to close.

## References
- All children `bzf.{1..7}`.

## Completion
- [ ] _to be filled on completion_
