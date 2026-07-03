# fluxvale-bzf.5 — Balance gate: block Pod deploy when credits exhausted

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.4`

## Goal
Prevent Pod creation/deploy when the user's wallet balance is at/below zero (or a configurable threshold), returning a clear error.

## Scope
- Balance-check change module/policy on `Pod.create` (and deploy).
- Frontend-consumable JSON:API error when blocked.
- Tests: exhausted balance → blocked; funded balance → allowed.

## Validation
- Zero/negative balance → deploy blocked with actionable error; positive balance → allowed.

## References
- Metering `bzf.4`; `infrastructure/resources/pod.ex` (create action).

## Completion
- [ ] _to be filled on completion_
