# beads Epic: 08p — Bruno real-env verification against staging

## Goal

Run the Bruno API smoke suite against **staging** — a real environment with real K8s — on a schedule, exercising the full create → deploy → verify → destroy flow. This catches real-env integration issues (deploy orchestration, subdomain/TLS routing, cert issuance, drift) that the per-PR compose stack and ExUnit structurally cannot.

## Context

Continuation of the Dev Verification Automation epic (`fluxvale-64o`). Bruno-per-PR (`fluxvale-64o.5`, merged) validates each PR's build against a **synthetic** compose stack (`K8S_ENABLED=false`). This epic points Bruno at staging (`K8S_ENABLED=true`, real Postgres / Authentik / Traefik / cert-manager) for the integration-monitoring tier — the place where Bruno's "black-box over real HTTP against a real environment" value is least redundant with ExUnit.

The shift in framing that drove this epic: running Bruno only against the synthetic compose stack undersold it (maximal overlap with ExUnit). The unique value is the real-env, write-path tier — synthetic transaction monitoring against staging.

**Depends on `fluxvale-vk7` (PAT auth):** `dev-login` is compile-gated out of the prod release, and OIDC can't be driven headlessly, so Bruno authenticates with a PAT bearer token.

## Decisions

- **Write-path smoke, not read-only.** Exercising the real K8s deploy path on staging is the whole point. Flow: create → deploy → poll until running → (verify subdomain routing) → destroy (self-cleaning). Industry pattern: synthetic transaction monitoring.
- **Cadence: every 12h.** ~14 cert issuances/week with cleanup — within Let's Encrypt's ~50/week limit. Not per-PR (per-PR stays on the compose stack).
- **Auth:** PAT bearer token from `fluxvale-vk7`, stored as a GitHub secret.
- **Monitoring, not a gate:** reports visibly; does not block staging deploys.
- **PAT dashboard UI is explicitly out of scope** — deferred to `fluxvale-eqh` (CLI era). PATs are minted via a release task for now.

## Sub-task Breakdown

| Issue | Task | Depends on | Status |
|---|---|---|---|
| `fluxvale-08p.1` | Bruno staging collection (create/deploy/verify/destroy, PAT auth) | `fluxvale-vk7` | open |
| `fluxvale-08p.2` | Scheduled CI run against staging (every 12h, PAT secret) | `fluxvale-08p.1` | open |

## Dependency Graph

```
fluxvale-vk7 (PAT auth backend)  ← external prerequisite
        │ blocks
        ▼
fluxvale-08p.1 (Bruno staging collection)
        │ blocks
        ▼
fluxvale-08p.2 (Scheduled CI run)
```

## Scope

- **In:** Bruno staging env + collection; every-12h scheduled workflow; PAT-based auth.
- **Out:** Per-PR staging runs (per-PR stays on compose). A prod target (later). The PAT dashboard UI (deferred to `fluxvale-eqh`).

## Validation

- `bru run` against staging passes end-to-end: pod reaches `running` and `destroy` leaves no K8s resources.
- The scheduled workflow runs every 12h and reports pass/fail without blocking deploys.

## References

- Parent epic: `fluxvale-64o` (Dev Verification Automation)
- Depends on: `fluxvale-vk7` (PAT auth)
- Builds on: `fluxvale-64o.5` (Bruno per-PR), `fluxvale-64o.9` (compose stack)
- Deferred sibling: `fluxvale-eqh` (PAT management UI)

## Completion

- **Status:** Planning
