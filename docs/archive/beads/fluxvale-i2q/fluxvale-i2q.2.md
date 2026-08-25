# beads Task: i2q.2 — Staging Subdomain Assignment

## Goal

Replace the hardcoded `if/else` domain logic in `ingress_spec/2` with a data-driven `domain` field on the `Cluster` resource, so staging pods get `<slug>.staging.fluxvale.app` with TLS from the wildcard cert.

## Context

The `ingress_spec/2` function in `FluxVale.Infrastructure.Pod` currently hardcodes:
- Production: `domain: "fluxvale.app"`, TLS on, `tls_secret_name: "wildcard-fluxvale-app-tls"`
- Everything else (including staging): `domain: "localhost"`, TLS off

Staging pods are unreachable via real URLs, blocking E2E validation of the ingress pipeline. Now that i2q.1 deployed the `*.staging.fluxvale.app` wildcard cert and Reflector replicates it to app namespaces, we can enable real staging domains.

**Prerequisite:** `fluxvale-i2q.1` (wildcard cert rollout + Reflector) — COMPLETE.

## Decisions

- **`domain` field on Cluster**: Add a nullable `domain` attribute to the `Cluster` Ash resource. Staging cluster gets `domain: "staging.fluxvale.app"`, production gets `domain: "fluxvale.app"`, local/dev gets `domain: nil` (falls back to `"localhost"`).
- **Data-driven `ingress_spec/2`**: The `production?` binary branch is removed. Domain comes from `cluster.domain || "localhost"`. TLS is enabled when `domain != "localhost"`. The `production?` variable is eliminated entirely.
- **TLS secret name derivation**: Computed from domain via `wildcard-#{String.replace(domain, ".", "-")}-tls`:
  - `"fluxvale.app"` → `"wildcard-fluxvale-app-tls"` (matches existing cert)
  - `"staging.fluxvale.app"` → `"wildcard-staging-fluxvale-app-tls"` (matches i2q.1 cert)
- **Nullable for backward compat**: Existing cluster rows get `NULL` domain. The fallback `cluster.domain || "localhost"` means existing local clusters keep working unchanged.
- **No live server execution required for this PR**: This is a pure code change. Live E2E verification (deploying a pod to staging and curling the URL) is `fluxvale-i2q.3`.

## Implementation Plan

1. **Add `domain` attribute** to `Cluster` resource (`cluster.ex`):
   - `attribute :domain, :string, allow_nil?: true, public?: true`
   - Add `:domain` to `create` and `update` action accept lists
2. **Generate migration** via `mix ash.codegen` — adds nullable `domain` column to `clusters` table
3. **Rewrite `ingress_spec/2`** in `pod.ex`:
   - Remove `production?` variable
   - `domain = cluster.domain || "localhost"`
   - `tls_enabled = domain != "localhost"`
   - `tls_secret_name: if(tls_enabled, do: tls_secret_name(domain))`
   - Add `tls_secret_name/1` private helper
4. **Update tests**:
   - `pod_test.exs`: Add staging cluster deploy test asserting `domain == "staging.fluxvale.app"`, `tls == true`, `tls_secret_name == "wildcard-staging-fluxvale-app-tls"`
   - `pod_test.exs`: Update production test to set `domain: "fluxvale.app"` on the cluster (or verify backward compat with nil domain + `:production` environment)
   - `cluster_test.exs`: Add domain field to create/update tests

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-i2q.1` (wildcard cert to app namespaces) — COMPLETE
- Precedes: `fluxvale-i2q.3` (production subdomain E2E)
- Code: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`ingress_spec/2`, line 576)
- Code: `apps/platform/lib/flux_vale/domains/infrastructure/resources/cluster.ex` (attributes, actions)
- Code: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex` (`build_manifest`, consumes `:domain`)

## Validation

- `mix test` passes with maintained coverage
- Staging cluster deploy produces `Host(\`<slug>.staging.fluxvale.app\`)` with TLS + correct secret name
- Local cluster deploy still produces `Host(\`<slug>.localhost\`)` with no TLS
- Production cluster deploy still produces `Host(\`<slug>.fluxvale.app\`)` with TLS + correct secret name
- Live E2E (curl staging URL) deferred to `fluxvale-i2q.3`

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-06-23
- **Closed at:**
- **Merged via:**
- **Outcome:**
