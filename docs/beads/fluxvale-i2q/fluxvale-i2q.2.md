# beads Task: i2q.2 — Staging Subdomain Assignment

## Goal

Fix hardcoded `localhost` domain in the Pod deployer so staging pods get real subdomains like `hidden-waterfall-4821.staging.fluxvale.app` instead of `hidden-waterfall-4821.localhost`.

## Context

The `ingress_spec/2` function in `FluxVale.Infrastructure.Pod` currently returns:
- Production: `fluxvale.app`
- Everything else (including staging): `localhost`

This means staging pods are not reachable via a real URL, which blocks any end-to-end testing of the ingress pipeline. We need staging to use a real domain so we can validate Traefik routing + TLS before touching production.

**Prerequisite:** `fluxvale-i2q.1` (wildcard cert rollout to app namespaces) must be complete first — otherwise the IngressRoute will request a new cert via `certResolver`, which is wasteful and may fail.

## Decisions

- **Staging domain**: `staging.fluxvale.app` (not `staging.fluxvale.com` — `.com` is for the control plane)
- **Wildcard strategy**: A dedicated `*.staging.fluxvale.app` wildcard cert (created in `i2q.1`). The existing `*.fluxvale.app` cert does NOT cover `<slug>.staging.fluxvale.app` — it only matches single-label subdomains.
- **Cluster record update**: The `Cluster` resource needs a `domain` field. Staging cluster should have `domain: "staging.fluxvale.app"`. Move domain selection from hardcoded `if/else` to data-driven via the Cluster record.

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-i2q.1` (wildcard cert to app namespaces)
- Precedes: `fluxvale-i2q.3` (production E2E)
- Code: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`ingress_spec/2`)
- Code: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex` (`build_manifest`)

## Validation

- Deploy a test pod to the staging cluster
- `curl -v https://<subdomain>.staging.fluxvale.app` returns the app with valid TLS
- No `certResolver` requests are made (wildcards are reused)

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
