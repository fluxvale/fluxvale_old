# beads Task: i2q.4 — Custom Domain Support (Backend)

## Goal

Create a `Domain` Ash resource and the K8s primitives (cert-manager `Certificate`,
IngressRoute custom-host) that let a user point their own domain at a pod with
automatic TLS, then wire that into the pod deploy/destroy flow.

## Context

The `Pod` resource already has an auto-generated `subdomain` routed via a single
`app-ingress` IngressRoute that references a platform-wide **wildcard** cert
(`*.fluxvale.app` / `*.staging.fluxvale.app`), established in `fluxvale-i2q.1` and
`fluxvale-i2q.2`. Wildcard certs only cover FluxVale-owned domains — they **cannot**
cover a user's own domain (`myapp.example.com`).

`fluxvale-i2q.3` proved the basic ingress + TLS pipeline end-to-end. This task adds
custom-domain support on top of it. For MVP, limit to **1 custom domain per pod**.

The JSON:API exposure (list/add/remove endpoints) is a **separate** task —
`fluxvale-i2q.5`. This task delivers the resource, its internal actions, the K8s
primitives, and the pod-flow integration, all testable via the code interface.

## Scope — split into two sequenced PRs

i2q.4 spans four layers (data model, K8s primitives, DNS validation, pod-flow
integration) and is too large for one reviewable PR. It is split at a clean seam:
**building blocks** (pure additions, zero behavior change) vs. **integration**
(changes the existing pod flow + carries the infra prerequisite).

### PR 1 — Domain resource + K8s primitives (`i2q.4-domain-resource`)

Pure additions, fully unit-tested in isolation, no change to existing pod behavior.

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` | **NEW** — `Domain` Ash resource. |
| `lib/flux_vale/domains/infrastructure/resources/domain/status.ex` | **NEW** — enum `pending / verified / active / error`. |
| `lib/flux_vale/domains/infrastructure.ex` | Register `Domain` resource (no JSON:API routes yet beyond defaults — exposure is i2q.5). |
| `priv/repo/migrations/*_add_domain_resource.exs` + `priv/resource_snapshots/repo/domains/` | Generated via `mix ash.codegen`. |
| `lib/flux_vale/clients/k8s/resources/certificate.ex` | **NEW** — cert-manager `Certificate` CRD CRUD (create/get/delete) over `cert-manager.io/v1`. |
| `lib/flux_vale/clients/k8s/resources/ingress.ex` | Extend `build_manifest` to support a **standalone custom-host** IngressRoute: `host` (full domain) + `tls_secret_name`, no subdomain/domain composition. Backward compatible. |
| `lib/flux_vale/clients/k8s/dns.ex` | **NEW** — CNAME/A resolution: `resolves_to?/2` compares a domain's resolved target against the cluster ingress IP/host. Pure module wrapping `:inet_res`. |
| `test/.../domain_test.exs`, `certificate_test.exs`, `dns_test.exs` + `ingress_test.exs` additions | Unit tests for each. |

### PR 2 — Pod-flow integration + infra prerequisite (`i2q.4-domain-integration`)

Branches off PR 1 after it merges. Changes pod deploy/destroy and adds the HTTP-01 issuer.

| Area | Change |
|------|--------|
| `infra/kubernetes/cert-manager/clusterissuer-production-http01.yaml` | **NEW** — dedicated HTTP-01 ClusterIssuer (`letsencrypt-production-http01`) whose solver `ingress.class` points at Traefik. Added to the issuers Ansible role. |
| `lib/.../resources/pod.ex` `deploy` | After the primary `app-ingress`, for each `verified`/`active` Domain create its standalone IngressRoute (`app-ingress-<sanitized>`) + the cert-manager `Certificate` CRD referencing the HTTP-01 issuer. |
| `lib/.../resources/pod.ex` `destroy` / `teardown_k8s_resources` | Cascade: delete each Domain's IngressRoute + `Certificate` CRD, then the `Domain` records (DB cascade via `belongs_to :pod`). |
| `lib/.../resources/domain.ex` | `:verify` action: runs DNS check → on success sets `verified` and creates the per-domain `Certificate` CRD + standalone IngressRoute (idempotent upsert). |
| `test/.../pod_test.exs` | Deploy-with-domain and destroy-cascade integration tests. |

## Decisions

### Data model
- **Separate `Domain` resource** (not JSONB array on `Pod`): `name`, `status`,
  `certificate_secret_name`, `belongs_to :pod`, `belongs_to :user` (for authorization).
- **Status enum**: `pending → verified → active → error`.
- **1 domain per pod** enforced by a unique identity on `[:pod_id]` (MVP limit).

### TLS strategy — cert-manager HTTP-01 (corrected from original plan)
The original plan assumed "HTTP-01 works because Traefik serves
`/.well-known/acme-challenge/`." This is **incorrect for cert-manager**: cert-manager
needs an `http01` solver in the issuer, and Traefik only serves that path if it is the
ACME client itself (which it is not — Traefik has no `certificatesResolvers` configured).

Findings that drove this:
- `infra/kubernetes/cert-manager/clusterissuer-production.yaml` has **only** a
  DNS-01/Cloudflare solver. DNS-01 cannot issue for a user's own domain (we don't
  control their DNS).
- Traefik has no ACME resolver (`infra/helm/traefik`, `infra/flux/base/helm`).

Decision: **add a dedicated cert-manager HTTP-01 ClusterIssuer**
(`letsencrypt-production-http01`) whose solver creates a transient Ingress routed by
Traefik's ingress class. Per-domain `Certificate` CRD references it. Reasons:
1. Consistency — the platform already standardized on cert-manager (i2q.1); the
   `Domain.certificate_secret_name` maps to a cert-manager secret that Traefik
   references via `tls.secretName`, identical to the wildcard path.
2. cert-manager `Certificate` exposes `.status.conditions[Ready]` — a clean
   reconciliation target for the deferred verified→active flip.
3. Smaller, contained infra change vs. enabling Traefik ACME (account-key storage,
   `certificatesResolvers` config) whose cert-storage model conflicts with a
   per-domain `certificate_secret_name`.

### IngressRoute strategy — one IngressRoute per custom domain
Each custom domain gets its own IngressRoute `app-ingress-<sanitized-domain>` with a
single `Host(<domain>)` rule and its own `tls.secretName`. The primary `app-ingress`
( wildcard-cert subdomain route) is untouched. Reasons: independent lifecycle
(add/remove = one create/delete, no read-modify-write of the shared route), independent
TLS, clean 1:1 mapping to Domain records under Server-Side Apply, and failure
isolation (one bad domain never clobbers the primary route).

### Cert-readiness lifecycle — async, defer reconciliation
Domain → `pending`; CNAME check → `verified`; create `Certificate` CRD. Return
`verified` immediately. The `verified → active` flip (polling the Certificate CRD's
Ready condition) is **deferred** to a follow-up reconciliation step/worker (the
project has a job queue per ADR `04_job_queue.md`). MVP surfaces `verified` as
"cert requested"; `active` is a later enhancement. A follow-up beads issue will be
filed for the reconciliation worker.

### CNAME prerequisite
Before creating the Certificate, validate the user's domain resolves to the cluster's
ingress IP/host via `FluxVale.Clients.K8s.Dns.resolves_to?/2`. On mismatch the Domain
stays `pending` with a clear `status_message`.

### PR 2 follow-ups (from PR-1 code review)
- **Enforce the status state machine.** PR 1 documents `pending → verified → active`
  but does not gate transitions (the generic `:update` accepts any status). PR 2 must
  add a `Domain.StatusTransition` validation (mirroring `Pod.StatusTransition`) and
  remove `:status` from the generic `:update` accept list; status should move only via
  the `:verify` action and the reconciliation worker.
- **Global uniqueness on `name` for live domains.** PR 1 only enforces
  `unique_domain_per_pod` + `unique_name_per_pod`. Two pods can both hold a `:pending`
  `myapp.example.com`. Since a domain resolves to one target, PR 2's `:verify` must
  reject verifying a name already `verified`/`active` on another pod (e.g., a partial
  unique index `WHERE status IN ('verified','active')`, or an explicit check in verify).

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-i2q.3` (production E2E validation) — COMPLETE
- Precedes: `fluxvale-i2q.5` (domain management API), `fluxvale-i2q.6` (domain UI)
- Pod resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- Ingress module: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex`
- K8s resource test pattern: `apps/platform/test/flux_vale/clients/k8s/resources/ingress_test.exs`
- Existing cert manifests: `infra/kubernetes/identity/certificate-authentik.yaml`
- Issuers: `infra/kubernetes/cert-manager/clusterissuer-production.yaml`
- Job queue ADR: `.agent_notes/docs/04_job_queue.md`
- cert-manager Certificate docs: https://cert-manager.io/docs/usage/certificate/

## Validation

### PR 1
- [ ] `Domain` resource exists with correct attributes, relationships, and unique-per-pod identity
- [ ] `ash.codegen` migration + snapshot committed; `mix ecto.migrate` clean
- [ ] `Certificate` k8s module builds a correct `cert-manager.io/v1` manifest (unit test on manifest)
- [ ] `Ingress` module emits a standalone custom-host IngressRoute with `tls.secretName` (unit test)
- [ ] `Dns.resolves_to?/2` returns expected booleans for matching/mismatching records (unit test)
- [ ] `mix test` passes; coverage maintained vs main

### PR 2
- [ ] HTTP-01 ClusterIssuer manifest present (dry-run validated; live apply is a separate gated step)
- [ ] Deploying a pod with a `verified` domain creates the per-domain IngressRoute + Certificate CRD
- [ ] Destroying a pod cascades: IngressRoute + Certificate CRD + Domain records removed
- [ ] `:verify` action: DNS match → `verified` + CRD/IngressRoute created; DNS miss → stays `pending`
- [ ] `mix test` passes; coverage maintained vs main

### Deferred (not in i2q.4)
- [ ] `verified → active` reconciliation worker (follow-up issue)
- [ ] Live `curl -v https://custom-domain.com` E2E (requires a real domain + DNS; gated live step)

## Completion

- **Status:** In Progress (PR 1 merged; PR 2 pending — task stays open)
- **Claimed at:** 2026-07-03
- **PR 1 (resource + primitives):** merged via PR #242 — Domain resource + migration/snapshot, Certificate k8s module, Ingress custom-host support, Dns validator. 469 tests, 94.9% coverage.
- **PR 2 (integration + infra):** pending
- **Closed at:**
- **Merged via:** PR #242 (PR 1)
- **Outcome:** (PR 1) Landed the Domain data model + cert-manager Certificate / Dns / Ingress custom-host primitives with no change to existing pod behavior.
