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

## PR 2 Implementation Plan (drafted 2026-07-07)

### Resolved: cluster-ingress target source

**Decision: (b) new `Cluster.ingress_host` attribute + migration.**

`Cluster` is per-region (not global — the schema supports multiple clusters,
one per region; `ResolveClusterFromRegion` routes pods to the matching cluster).
A custom domain on an EU-cluster pod must CNAME to the EU ingress, so the
ingress target must be per-cluster, not a single global env var. This matches
the existing per-cluster `domain`/`kubeconfig_path` pattern; seeds read
`INGRESS_HOST` per-cluster the same way they already read `APP_DOMAIN`.

### Implementation sequence

Ordered so each step is independently testable before the next begins.

#### Step 1 — HTTP-01 ClusterIssuer manifest + Ansible role

Pure infra, no Elixir changes. Dry-run validated only; live apply is a separate
gated step (see Live Server Execution Rule in AGENTS.md).

| File | Change |
|------|--------|
| `infra/kubernetes/cert-manager/clusterissuer-production-http01.yaml` | **NEW** — `ClusterIssuer letsencrypt-production-http01` with an `http01` solver whose `ingressClassName` is `traefik`. Reuses the same ACME email/account as the DNS-01 issuer. |
| `infra/ansible/roles/cert_manager_issuers/tasks/main.yml` | Add a task to `kubectl apply` the new manifest + a readiness check mirroring the existing staging/production issuer blocks. |
| `infra/ansible/roles/cert_manager_issuers/defaults/main.yml` | Document the new issuer name in defaults (no templating change — static YAML). |

Validation: `kubectl apply --dry-run=server` against a kind cluster; `ansible-playbook --check` (local kind only).

#### Step 2 — Cluster ingress_host + Domain status state machine + global uniqueness

Resource-layer changes (two resources, no K8s calls), fully unit-testable.

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/cluster.ex` | Add `attribute :ingress_host, :string` (`allow_nil? true`, `public? true`). Add to `create`/`update` accept lists. This is the cluster's ingress IP or canonical hostname (e.g. `203.0.113.10` or `eu-ingress.fluxvale.app`) that user CNAMEs must point at. |
| `lib/flux_vale/seeds.ex` (`seed_clusters!/0`) | Read `INGRESS_HOST` env var per-cluster, mirroring the existing `APP_DOMAIN` pattern. Update existing clusters if the value differs. |
| `priv/repo/migrations/*_add_ingress_host_to_clusters.exs` + `priv/resource_snapshots/repo/clusters/` | Generated via `mix ash.codegen`. **Watch for pods-nullable drift** (see apps/platform/AGENTS.md "pods nullable drift recurs on EVERY ash.codegen run") — discard any unrelated pods alter/snapshot. |
| `lib/flux_vale/domains/infrastructure/resources/domain/status_transition.ex` | **NEW** — `Ash.Resource.Validation` mirroring `Pod.StatusTransition`. Allowed: `pending → verified, error`; `verified → active, error`; `active → error`; `error → pending` (retry). |
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` | Add `validate Domain.StatusTransition` to a new `:verify` update action; **remove `:status` from the generic `:update` accept list** (status moves only via `:verify` and the deferred reconciliation worker). Add a verify-time uniqueness check: reject `:verify` if another Domain with the same `name` is already `verified` or `active` on a different pod. |
| `priv/repo/migrations/*_add_partial_unique_index_on_active_domains.exs` | **NEW** (hand-written, not codegen) — `CREATE UNIQUE INDEX domains_name_active_unique ON domains(name) WHERE status IN ('verified','active')`. DB-level backstop for the verify-time check. |

Validation: unit tests for Cluster.ingress_host round-trip; Domain allowed/forbidden transitions; test that verifying a name already active on another pod fails; test that two `pending` same-name domains coexist.

#### Step 3 — `Domain :verify` action (DNS check + K8s side effects)

The core integration logic.

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` | `update :verify` action: accept `[]`; in an `after_action` hook — resolve the pod's cluster + kubeconfig, read `cluster.ingress_host` (error clearly if nil), call `Dns.resolves_to?(domain.name, cluster.ingress_host)`. On match: set `status: verified`, derive `certificate_secret_name` (`<sanitized-domain>-tls`), idempotently create `Certificate` CRD + standalone `IngressRoute` (`app-ingress-<sanitized>`), set `status_message` nil. On mismatch: keep `pending`, set `status_message` with CNAME instructions. |
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` (code_interface) | `define :verify`. |

Sanitization helper: domain → K8s-safe name (`myapp.example.com` → `myapp-example-com`), already half-implied by the `certificate_secret_name` convention.

Validation: Mimic-based tests mirroring `pod_test.exs` patterns — stub `Dns.resolves_to?/3`, `Certificate.create`, `Ingress.create`; assert transitions + that K8s calls fire only on DNS match; assert idempotency (re-verify doesn't error).

#### Step 4 — Pod `deploy` cascade for custom domains

Wire verified/active domains into the pod deploy flow.

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/pod.ex` (`deploy` action) | After the primary `app-ingress` succeeds, load the pod's Domains (`Domain.get_by_pod`) and for each `verified`/`active` domain: idempotently create the standalone `IngressRoute` (`app-ingress-<sanitized>`) + `Certificate` CRD referencing `letsencrypt-production-http01`. Failure here degrades the domain to `error` (via Domain update) but does **not** fail the pod deploy — the primary route must stay up. |

Validation: extend `pod_test.exs` with a "deploy pod with verified domain" case asserting both the primary `app-ingress` and the per-domain IngressRoute + Certificate are created; a "deploy with no domains" case asserting no extra calls.

#### Step 5 — Pod `destroy` / `teardown_k8s_resources` cascade

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/pod.ex` (`teardown_k8s_resources/2`) | Before deleting the namespace, load the pod's Domains and for each: `safe_delete` the per-domain `IngressRoute` (`app-ingress-<sanitized>`) and `Certificate` CRD. The `domains` table rows are removed by the existing `belongs_to :pod` DB cascade (or an explicit destroy if cascade isn't configured — verify). |

Validation: extend the destroy test to assert per-domain IngressRoute + Certificate deletes fire; assert DB rows gone.

### Decisions captured during planning

- **Cluster.ingress_host attribute** (engineer-approved 2026-07-07): per-cluster ingress IP/host for DNS validation, mirroring the existing per-cluster `domain`/`kubeconfig_path` pattern. Read by `Domain :verify` via the domain's pod → cluster relationship.
- **Domain K8s side effects live in Domain, not Pod.** The `:verify` action owns cert + IngressRoute creation for its domain. Pod deploy re-creates them idempotently for already-verified domains (covers the case where a domain was verified after a pod was destroyed and redeployed). This keeps Domain the single source of truth for its own K8s footprint.
- **Pod deploy domain failures are non-fatal.** A failing per-domain cert/IngressRoute creation marks that Domain `error` but leaves the pod `running`. Rationale: the primary subdomain route is the critical path; a broken custom domain should not take down the pod.
- **Idempotency via Server-Side Apply.** Both `Certificate.create` and `Ingress.create` use `Kubereq.apply` (SSA) — re-running verify or re-deploying produces 200 (updated) not 409. This is already true of PR 1; PR 2 relies on it rather than adding read-before-write guards.
- **No `verified → active` worker in this PR.** Per the original plan, the reconciliation worker (polling Certificate Ready condition) is deferred to a follow-up beads issue. MVP surfaces `verified` as "cert requested."
- **`status` removed from generic `:update` accept list.** This is a breaking change to the code interface but safe: no caller currently sets `:status` via `:update` (the PR-1 default `update: [:status, ...]` was never exercised). The deferred worker will use a dedicated `:mark_active` action added in the follow-up issue.

### ⚠️ Live server execution

This PR adds an HTTP-01 ClusterIssuer manifest and Ansible task. **Applying the
issuer to a live cluster is a gated step** — the manifest is dry-run validated
in CI/local only; live apply requires explicit engineer permission under the
Live Server Execution Rule. This plan does not include a live apply.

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

- **Status:** Closed
- **Closed at:** 2026-07-08
- **Merged via:** PR #242 (PR 1), PR #250 (PR 2a), PR #254 (PR 2b)
- **Outcome:** Full custom-domain backend: Domain resource with verification lifecycle (pending → verified → active), DNS CNAME validation against per-cluster ingress_host, cert-manager HTTP-01 Certificate CRD per domain, standalone IngressRoute per domain, pod deploy/destroy cascade for verified domains. The only deferred item is the verified → active reconciliation worker (follow-up issue).
- **PR 1 (resource + primitives):** merged via PR #242 — Domain resource + migration/snapshot, Certificate k8s module, Ingress custom-host support, Dns validator. 469 tests, 94.9% coverage.
- **PR 2a (resource + infra layer):** merged via PR #250 — `i2q.4-domain-integration` branch
  - Split rationale: Steps 1-2 are pure additions (no existing behavior change), fully unit-tested in isolation, mirroring PR 1's "building blocks" philosophy. Steps 3-5 modify the critical pod deploy/destroy path and deserve their own review surface.
  - ✅ Step 1: HTTP-01 ClusterIssuer manifest + Ansible apply/readiness task + defaults (infra-only, dry-run validated offline)
  - ✅ Step 2: Cluster.ingress_host attribute + seeds (INGRESS_HOST) + migration; Domain.StatusTransition validation; :status removed from Domain :update accept; partial unique index domains_name_active_unique; 12 new tests (9 state-machine + 3 uniqueness), 3 existing tests updated. 489 tests, 0 failures. Dialyzer clean. Coverage 94.2% (up from 93.64% baseline). Lint clean.
- **PR 2b (integration layer):** `i2q.4-domain-integration-2` worktree off `origin/main`
  - ✅ Step 3: Domain :verify action — DNS check via Dns.resolves_to?/2 against cluster.ingress_host; on match creates Certificate CRD + standalone IngressRoute (idempotent via SSA), sets :verified; on mismatch stays :pending with CNAME instructions. Global uniqueness check rejects verifying a name already live on another pod. Self-transitions allowed in StatusTransition for metadata updates.
  - ✅ Step 4: Pod deploy cascade — after primary ingress, creates per-domain IngressRoute + Certificate for verified/active domains. Non-fatal: failed domains marked :error, pod stays :running.
  - ✅ Step 5: Pod destroy cascade — tears down per-domain IngressRoute + Certificate, deletes domain records (FK constraint requires this before pod deletion).
  - 515 tests, 0 failures. Dialyzer clean. Coverage 95.4% (up from 93.64% baseline). Lint clean.
- **Closed at:**
- **Merged via:** PR #242 (PR 1)
- **Outcome:** (PR 1) Landed the Domain data model + cert-manager Certificate / Dns / Ingress custom-host primitives with no change to existing pod behavior. (PR 2a) HTTP-01 issuer + ingress_host attribute + status state machine + global active-name uniqueness — building blocks for the integration layer.
