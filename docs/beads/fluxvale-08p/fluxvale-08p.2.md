# beads Task: 08p.2 — Scheduled CI run against staging

## Goal

A GitHub Actions workflow that runs the Bruno staging suite on a schedule (every 12h) and reports pass/fail — the monitoring tier that surfaces real-env drift.

## Context

Child 2 of the Bruno-against-staging epic (`fluxvale-08p`). Closes the loop on child `.1` (the staging collection) by scheduling it. This is monitoring, not a deploy gate — it reports visibly (red workflow runs / notifications) but does not block staging deploys.

## Decisions

- **Cadence:** `schedule: cron` every 12h (≈ 14 cert issuances/week with cleanup — within Let's Encrypt limits). Optionally also trigger post-deploy via FluxCD reconciliation, but `schedule` is the v1.
- **Secret:** the PAT (minted via `fluxvale-vk7`'s release task) stored as a GitHub Actions secret; injected as the token env for `bru run`.
- **Non-gating:** unlike the per-PR smoke job, this runs on `schedule` (not `pull_request`), so it never blocks a merge.
- **Logs on failure:** dump platform logs + Bruno output for diagnosis.

## Scope Boundaries

- **In:** the scheduled workflow; secret wiring; failure reporting.
- **Out:** The Bruno collection itself (`08p.1`). Notification routing (Slack/email) — wire the basics, refine later.

## References

- Parent: `fluxvale-08p`; depends on `08p.1` (the staging collection) and `fluxvale-vk7` (the PAT)
- Pattern reference: `.github/workflows/smoke-tests.yml` (per-PR Bruno run, `fluxvale-64o.5`)

## Validation

_To be completed during implementation._

## Completion

- **Status:** Planning
