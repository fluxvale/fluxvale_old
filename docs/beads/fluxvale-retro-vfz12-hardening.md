# Retro: vfz.12 session hardening (PR batch)

Bundles three process-hardening fixes distilled from the fluxvale-vfz.12 session retro
(PR #325). Each fix's full evidence / fix-layer / proposed-fix / validation lives in its
beads issue; this doc tracks the batch.

## Issues delivered
- **fluxvale-4mg** — platform AGENTS.md: note that `fluxvale-test-pg` must be `docker start`ed when it already exists (the `docker run` one-liner collides with the stopped container).
- **fluxvale-vqj** — platform AGENTS.md: deploy-path Secrets must precede the Deployment that references them; mocked K8s unit tests don't catch the ordering (vfz.12 shipped the misorder; only the automated review caught it).
- **fluxvale-icq** — ci.yml: the `wait-for-codecov` wrapper's hard-fail timeout (10 min) blocked the "all green" merge signal on slow first-push PRs. Made the timeout non-fatal (`core.warning`), since `main` has no branch-protection required check on this job and the authoritative gate is Codecov's own `codecov/patch` status + the local quality-gate's pre-push patch check. A real Codecov *failure* is still caught (setFailed on `conclusion !== success`).

## Validation
- `ci.yml` parses as valid YAML (ruby `YAML.load_file`). Full JS behavior is exercised by this PR's own CI run.
- AGENTS.md changes are docs (no compile/lint/coverage gates apply).
- No app code changed → no dialyzer/coverage/types.ts.

## Completion
- **Status:** Closed
- **Closed at:** 2026-08-06
- **Merged via:** (PR# TBD at push)
- **Outcome:** Three retro-spawned process fixes shipped: two AGENTS.md notes + one CI timeout semantics change.
