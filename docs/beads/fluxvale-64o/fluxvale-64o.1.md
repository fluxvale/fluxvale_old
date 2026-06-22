# beads Task: 64o.1 — Playwright video recordings of key UX flows

## Goal

Record Playwright video (WebM) of key UX flows on web-touching PRs and attach them to the PR as artifacts — letting the reviewer watch the flow end-to-end rather than inferring from screenshots or local checkout.

## Context

Phase-2 higher-investment item in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Higher signal than screenshots (`64o.8`) but higher maintenance: pre-launch flow churn means specs need frequent re-recording. The spike decides whether this is "now" or "defer to post-launch".

Builds on the Playwright setup from `64o.8` (shared config, same target pages). Key difference: multi-step flow specs (login → dashboard → create pod → see it running) with `video: 'on'`, vs. `64o.8`'s single-page screenshots.

## Decisions

- **Reuse `64o.8`'s Playwright config:** Same `playwright.config.ts`, separate spec files tagged `@flow`.
- **Video mode:** `video: 'on'` for flow specs (not `'retain-on-failure'` — we want them every PR).
- **Flows (initial set):** dev-login → dashboard; create pod → list → detail. Expand as flows stabilize.
- **Artifact size:** WebM compresses well; cap retention at ~14 days. Consider trace files (`trace: 'on'`) for richer review — decision deferred to implementation.

## Scope Boundaries

- **In:** Flow specs with video, CI job variant uploading video artifacts.
- **Out:** Re-doing `64o.8`'s screenshot setup. Audio (none — these are silent screen captures).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation), `64o.8` (Playwright config reuse)
- Playwright video: https://playwright.dev/docs/videos

## Validation

- PRs touching web flows produce a video artifact viewable from the PR.
- Videos correctly capture the intended flow.

## Completion

- **Status:** Planning
- **Claimed at:** —
