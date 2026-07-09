# fluxvale-ozu.6 — Closeout: E2E verification & cleanup

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Closeout · **Deps:** `fluxvale-ozu.3`, `fluxvale-ozu.4`, `fluxvale-ozu.5`

## Goal

Verify the full deploy → ready flow end-to-end on staging, clean up dead helpers, and document the new pod lifecycle so the readiness behavior is durable beyond the code.

## Context

Closeout task; depends on `.3`, `.4`, `.5`. Gathers the epic into a single verification pass and removes the now-superseded dead code (`Deployment.wait_for_ready`, `PVC.wait_for_bound`) if the reconciler renders them unnecessary, plus updates docs.

## Decisions

- **E2E on staging:** deploy a known-good app, a slow-starting app, and a crash-looping image; assert status tracks honestly (pending → deploying → starting → running / error) across API and UI. Coordinate via the Bruno staging collection (`fluxvale-08p`) if applicable.
- **Dead-code cleanup:** delete `Deployment.wait_for_ready` (`deployment.ex:266-306`) and `PersistentVolumeClaim.wait_for_bound` (`persistent_volume_claim.ex:153`) if unused after `.4`; if the reconciler uses them, confirm call sites and retain.
- **Docs:** update `apps/platform/AGENTS.md` pod-lifecycle section and Pod resource notes to describe the new states and the reconciler; ensure root `AGENTS.md` references remain accurate.
- **Regression sweep:** confirm `.3`/`.4`/`.5` test suites all green together on a clean build; `MIX_ENV=test mix coveralls.json` and `npm run ci` from a clean checkout.

## Scope Boundaries

**In scope:** verification, cleanup, docs only.
**Out of scope:** new features.

## References

- Parent: `fluxvale-ozu`; deps: `fluxvale-ozu.3`, `fluxvale-ozu.4`, `fluxvale-ozu.5`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (`wait_for_ready`), `persistent_volume_claim.ex` (`wait_for_bound`)
- Bruno staging: `fluxvale-08p`

## Validation

- All three dependent tasks' gates green on one clean build.
- Staging flow matches the expected state machine.
- Dead helpers removed (or justified as retained) with no dangling references.
- Docs updated and accurate.

## Completion

_(filled on merge)_
