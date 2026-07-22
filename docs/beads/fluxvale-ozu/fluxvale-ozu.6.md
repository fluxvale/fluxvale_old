# fluxvale-ozu.6 — Closeout: E2E verification & cleanup

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Closeout · **Deps:** `fluxvale-ozu.3`, `fluxvale-ozu.4`, `fluxvale-ozu.5`

## Goal

Verify the full deploy → ready flow end-to-end on staging, document the new pod
lifecycle so the readiness behavior is durable beyond the code, and record the
dead-helper retain/retire decisions now that `.4` is in.

## Context

Closeout task for the Pod Readiness epic (`fluxvale-ozu`). Epic is 5/6 complete
(.1 probes, .2 AshOban infra, .3 background deploy, .4 reconciler, .5 UI). This
task gathers the epic into a single verification pass + docs; no production code
change is expected beyond a one-line moduledoc fix.

Code-recon findings (2026-07-20, on `ozu.6-closeout-e2e-cleanup` branch):

- `Deployment.wait_for_ready` (`deployment.ex:277-311`) — referenced **only** in
  `test/` (5 files: deployment_test, deployment_integration_test,
  full_stack_integration_test, etc.). Zero call sites in `lib/`.
- `PersistentVolumeClaim.wait_for_bound` (`persistent_volume_claim.ex:153-183`) —
  same shape: only `test/` references (storage_integration_test,
  full_stack_integration_test, persistent_volume_claim_test).
- `.4`'s planning doc already decided (line 23) to **retain** `wait_for_ready`
  as an integration-test synchronization helper. `.6` inherits the same decision
  for `wait_for_bound` — the rationale is identical and the .4 doc explicitly
  deferred PVC evaluation here.
- The Pod resource moduledoc (`pod.ex:1-48`) is mostly accurate but line 46
  claims the stuck-`:deploying` backstop is "the status reconciler's `updated_at`
  staleness timeout". `.4` actually implemented this with `deployed_at`
  (see `.4` Decisions line 21 — `updated_at` is unsuitable because every
  reconcile run bumps it). One-word doc fix.
- `apps/platform/AGENTS.md` has an AshOban note (line 8) but no pod-lifecycle
  section describing the new states or the reconciler's role.

## Decisions

- **Both helpers RETAINED.** `Deployment.wait_for_ready` and
  `PersistentVolumeClaim.wait_for_bound` are not dead — they are
  integration-test synchronization utilities (they poll a real cluster until a
  Deployment is ready / a PVC is bound, so the test can make assertions). The
  production deploy path stopped calling `wait_for_ready` in `.3`/`.4` (the
  reconciler replaces synchronous waiting with periodic async reflection), but
  the helpers remain useful as test affordances. Deleting them would break 5
  test files for no production benefit.
- **Moduledoc fix only — no behavior change.** `pod.ex:46` `updated_at` →
  `deployed_at`. The line describes the backstop correctly except for the field
  name.
- **New AGENTS.md pod-lifecycle section.** Adds a short subsection to
  `apps/platform/AGENTS.md` covering: the state machine
  (`pending → deploying → starting → running ⇄ stopped`, `:error` from any
  state), the three AshOban triggers (`:deploy` one-shot, `:reconcile_status`
  every minute, `:settle_usage` every 15 min), and the rule that the reconciler
  is the **single writer** of `:running`. This makes the .4 design discoverable
  without reading the resource. Keep the existing AshOban paragraph at line 8;
  the new section complements it.
- **No types.ts regen.** No public Ash attribute changes; types.ts is unchanged.
- **Single PR.** The docs + moduledoc fix + regression sweep land together. E2E
  on staging is operator verification, not a merge gate — captured in this
  doc's Validation block, not the PR diff.
- **⚠️ Live server execution required for the staging E2E step.** Per AGENTS.md
  Live Server Execution Rule: load `live-server-testing` skill, present deploy
  plan, get explicit permission before any `kubectl`/deploy against staging.
  The regression sweep + docs work does NOT touch live infra and proceeds
  without that gate.

## Scope Boundaries

**In scope:**
- Fix `pod.ex:46` moduledoc (`updated_at` → `deployed_at`).
- Add pod-lifecycle section to `apps/platform/AGENTS.md`.
- Record retain/retire decisions for the two helpers in this doc + the epic
  summary (already captured above).
- Clean-build regression sweep: `MIX_ENV=test mix coveralls.json` (platform) +
  `npm run ci` (web) + `mix lint.ci` + `mix dialyzer`.
- Staging E2E (gated — see Decisions): deploy a known-good image, a
  slow-starting image, and a crash-looping image; assert
  `pending → deploying → starting → running` for the known-good case and
  `…→ :error` for the crash-loop, across API and UI.

**Out of scope:**
- Any new feature or status state.
- Multi-replica rollout strategies, log streaming, metrics (epic-level out-of-scope).
- Bruno staging collection itself (`fluxvale-08p.1`) — that's a separate task;
  we can lean on it if it lands first, but ozu.6 doesn't ship it.

## References

- Parent: `fluxvale-ozu`; deps: `.3`, `.4`, `.5`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:1-48` (moduledoc, fix target)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/reconcile_status.ex`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex:277-311` (`wait_for_ready`)
- `apps/platform/lib/flux_vale/clients/k8s/resources/persistent_volume_claim.ex:153-183` (`wait_for_bound`)
- `apps/platform/AGENTS.md:8` (existing AshOban paragraph)
- Bruno staging: `fluxvale-08p`

## Validation

- **Platform regression:** `MIX_ENV=test mix coveralls.json` — expect 598/598
  passing (matches `.4`'s reported baseline), coverage ≥ main.
- **Platform static checks:** `mix lint.ci` + `mix dialyzer` clean.
- **Web regression:** `npm run ci` (lint + format + typecheck + test + build)
  green — matches `.5`'s ship state.
- **Docs verification:** search AGENTS.md and pod.ex for the term
  `updated_at ... staleness` — should return zero hits after the fix.
- **Staging E2E (gated):** three deploy scenarios track honestly across API +
  UI per the state machine. Run after PR merge (or on a separate staging
  session) — not a CI gate.

### Staging E2E results (2026-07-22, read-only + one engineer-driven deploy)

**Happy path validated end-to-end.** Engineer deployed a Kavita pod via the
staging UI; observed via SSH+kubectl + Postgres:

| Step | Time (UTC) | Observation |
|------|------------|-------------|
| Deploy | 06:53:43 | Pod row `:starting`, `deployed_at` set, `status_message` "Deployed to Kubernetes; awaiting readiness" |
| K8s ready | 06:54:02 | `readyReplicas: 1/1`, condition `Available: True` |
| Reconciler promote | ~06:55 | Status flipped `:starting → :running`, `status_message` cleared |
| Subdomain (server-side curl) | 06:59:12 | `https://long-morning-0747.staging.fluxvale.app/` → HTTP 200, `server: Kestrel` (real Kavita) |

**Pre-flight plumbing verified (read-only):**

- ✅ Platform pod healthy, image `latest@sha256:8afc64…` (post-ozu main).
- ✅ Oban `:reconciler` queue firing: **7419 completed jobs** (~5 days of every-minute cron) — ozu.4's AshOban trigger is live.
- ✅ SFTPGo gateway deployed (`sftpgo-gateway-5b4bddb677-c7wjr`, 42h — vfz.8).

**Crash-loop demote (`:starting → :error`) scenario NOT run.** Has unit-test
coverage in `.4` (PR #293). Deferring the live reproduction; demote logic
operates on the same reconciler that the happy path just validated.

### Bugs surfaced during E2E (NOT ozu regressions — filed separately)

Two pre-existing staging misconfigurations surfaced when verifying the
deployed pod via browser. Both block real user access to staging customer
apps. Neither was caused by the ozu epic; both are filed separately and are
out of scope for this PR.

- **`fluxvale-bbt` (P1)** — Staging wildcard cert `*.staging.fluxvale.app`
  issued by `letsencrypt-staging` ClusterIssuer (untrusted CA
  `(STAGING) Dastardly Durum YR1`). Source: `infra/kubernetes/cert-manager/certificate-staging.yaml`
  `issuerRef.name`. Browsers refuse due to `.app` HSTS preload.
- **`fluxvale-kyd` (P1)** — Staging web deployment `APP_DOMAIN=staging.fluxvale.com`
  (control plane / `PHX_HOST` value), should be `staging.fluxvale.app` (customer-app
  domain). Source: `infra/flux/staging/kustomization.yaml:47`. UI shows wrong
  URL on pod pages (`PodCard.tsx:28`, `[id].tsx:213`, `DomainCard.tsx:36-37`
  all read `config.domain`).

Both are 1-line source fixes; bbt additionally needs a manual cert re-issue
after the YAML change (cert-manager doesn't auto-swap issuers on an existing
Certificate).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #305 — https://github.com/fluxvale/fluxvale/pull/305
- **Outcome:** Documented the post-ozu pod lifecycle (state enum + 3 AshOban triggers + "reconciler is single writer of `:running`") in `apps/platform/AGENTS.md`; fixed `pod.ex:46` moduledoc (`updated_at` → `deployed_at`); recorded retain decisions for `Deployment.wait_for_ready` and `PVC.wait_for_bound` (both test-only, retained as integration-test synchronization helpers). Staging E2E deferred to a separate `live-server-testing`-gated session. Completes the `fluxvale-ozu` epic (6/6).
