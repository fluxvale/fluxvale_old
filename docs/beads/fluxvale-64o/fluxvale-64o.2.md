# beads Task: 64o.2 — Ephemeral review apps per PR

## Goal

Spin up a full ephemeral environment per PR — platform + web + Postgres + dynamic subdomain (e.g. `pr-N.pr.fluxvale.dev`) — with automatic teardown on merge/close, so the reviewer can click through the real app for any PR.

## Context

Phase-2 highest-investment item in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Highest reviewer signal but highest cost and highest early-days risk (heavy infra for a fast-moving app). The spike is very likely to defer this to post-launch; the engineer explicitly flagged it as "might not be practical yet."

All building blocks exist: per-PR Docker image builds (`platform-build.yml`/`web-build.yml` → GHCR), Traefik ingress + cert-manager, FluxCD with image-automation, K8s templates (`infra/kubernetes/templates/`). The work is wiring: dynamic namespace per PR, a DB per environment, secret management, subdomain + cert provisioning, and teardown on PR close.

## Decisions

- **Subdomain pattern:** `pr-<n>.pr.fluxvale.dev` (needs wildcard DNS + wildcard cert via cert-manager).
- **Lifecycle:** `pull_request` (opened/synchronize) → deploy; `pull_request` (closed) → teardown. Idempotent re-deploy on push.
- **DB:** Ephemeral Postgres per review app (secrets via PR-scoped secret or generated). Migrations run on deploy.
- **Orchestration:** FluxCD `ImagePolicy`/`ImageRepository` (image-automation exists) or a GH Actions workflow applying parameterized templates from `infra/kubernetes/templates/`. Spike picks.
- **Auth:** Dev-login mode (`VITE_AUTH_MODE=dev`) — review apps are not real user environments.
- **Cost control:** Resource requests throttled; auto-teardown on PR close + a max-TTL safety net.

## Scope Boundaries

- **In:** Per-PR full-stack deploy, subdomain + cert, teardown, PR comment with URL.
- **Out:** Production parity (no real Authentik, no real billing). Persistent review data (ephemeral only).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation — likely deferred), `fluxvale-i2q` (networking/DNS — wildcard subdomain + cert)
- K8s templates: `infra/kubernetes/templates/{deployment,ingress,pvc,secret,service}.yaml`
- FluxCD: `infra/flux/{base,image-automation}/`
- GHCR images: `ghcr.io/fluxvale/fluxvale-{platform,web}`
- Dev-login: AGENTS.md (`VITE_AUTH_MODE=dev`)

## Validation

- Opening a PR deploys a reachable environment at `pr-<n>.pr.fluxvale.dev`.
- Merging/closing the PR tears it down (namespace + cert + DNS cleaned).
- PR comment shows the environment URL + status.

## Completion

- **Status:** Planning
- **Claimed at:** —
