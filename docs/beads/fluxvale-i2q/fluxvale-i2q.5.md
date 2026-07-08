# beads Task: i2q.5 — Domain Management API

## Goal

Expose the `Domain` resource through JSON:API REST endpoints so users can list, create, verify, and delete custom domains for their pods, with ownership enforcement via Ash authorization policies.

## Context

This task exposes the `Domain` resource from `fluxvale-i2q.4` through the JSON:API layer. The `Domain` resource already has the data model, ownership policies, code interface, and K8s side effects (verify action, pod deploy/destroy cascade) — but no `AshJsonApi.Resource` extension. Users currently have no HTTP API to manage their pod's domains.

The `Infrastructure` Ash domain already registers `Domain` as a resource and has the `AshJsonApi.Domain` extension. The `AshJsonApiRouter` already includes `FluxVale.Infrastructure`. So the only missing piece is the `json_api` block on the `Domain` resource itself, plus K8s cleanup in the destroy action.

## Decisions

### Routing — flat routes under `/domains` (not nested `/pods/:pod_id/domains`)

The original issue specified nested routes (`GET /api/pods/:pod_id/domains`, `POST /api/pods/:pod_id/domains`, `DELETE /api/domains/:id`). **AshJsonApi uses a single `base` per resource** — mixed nested + flat routes on the same resource aren't cleanly supported (verified in `deps/ash_json_api/lib/ash_json_api/resource/resource.ex`).

**Decision: flat routes under `base "/domains"`, consistent with Pod (`/pods`) and Cluster (`/clusters`):**

| Route | Method | Action | Description |
|-------|--------|--------|-------------|
| `/api/json/domains` | GET | `:read` (index) | List caller's domains (filterable by `pod_id`) |
| `/api/json/domains/:id` | GET | `:read` (get) | Get a single domain |
| `/api/json/domains` | POST | `:create` | Create a domain (starts in `pending` status) |
| `/api/json/domains/:id` | DELETE | `:destroy` | Delete a domain + clean up K8s resources |
| `/api/json/domains/:id/verify` | PATCH | `:verify` | Trigger DNS CNAME check + cert creation |

Clients filter by pod via standard JSON:API filtering: `GET /api/json/domains?filter[pod_id]=<uuid>`. The authorization policy (`relates_to_actor_via(:user)`) ensures users only see their own domains regardless.

### Create + verify are separate endpoints

The issue said "create triggers CNAME validation + cert creation," but the i2q.4 implementation separated these: `create` makes a `pending` domain, `verify` checks DNS + creates certs. The API exposes both. The frontend (i2q.6) can auto-call verify after create, or present a manual "Verify" button.

### K8s cleanup in Domain's `:destroy` action

The existing `:destroy` is the default (DB-only delete). The issue requires "remove a custom domain + clean up Certificate CRD and K8s Secret." **Add a `before_action` hook to `:destroy`** that:
- Loads the domain's pod (for namespace + kubeconfig resolution)
- Skips K8s cleanup if pod is nil or namespace is nil (pod already destroyed)
- Skips K8s cleanup if domain was never verified (`status: :pending`, no `certificate_secret_name`)
- Otherwise: `safe_delete` the per-domain IngressRoute (`app-ingress-<sanitized>`) + Certificate CRD (`<sanitized>`) — ignores not-found, propagates other errors

Non-not-found K8s errors fail the destroy so the API user gets feedback and can retry.

### Pod teardown interaction

Pod's `teardown_custom_domains` currently does its own K8s `safe_delete` loop + `Domain.destroy!`. With K8s cleanup now in Domain's destroy, the Pod's loop is redundant — and since the per-domain IngressRoute + Certificate live in the pod's namespace, **namespace deletion already garbage-collects them**.

**Decision: simplify `teardown_custom_domains`** — remove the `safe_delete` loop, call `Domain.destroy` (not `!`) with error handling. If a domain's destroy fails (K8s error), log and continue (the namespace deletion will clean up K8s resources). The domain DB records must still be deleted to satisfy the FK constraint before pod deletion — if `Domain.destroy` fails, fall back to a direct `Repo.delete_all` to unblock pod teardown (orphaned K8s resources in a namespace about to be deleted are acceptable; orphaned domain records blocking pod deletion are not).

### `pod_id` as JSON:API attribute

Confirmed via Ash source (`deps/ash/lib/ash/resource/relationships/belongs_to.ex`): `attribute_public?` defaults to the relationship's `public?` setting. Since `belongs_to :pod` has `public? true`, the generated `pod_id` attribute is public and receivable via JSON:API POST body — same pattern as Pod's `cluster_id` (tested in `pod_api_test.exs:34-36`).

### No `includes` for MVP

Relationships (`:pod`, `:user`) are `public? true`, so linkage data (id + type) appears in the JSON:API response by default. Full includes are deferred — the frontend can fetch the pod separately if needed.

## Implementation Plan

### Step 1 — Add `AshJsonApi.Resource` extension + `json_api` block to Domain

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` | Add `extensions: [AshJsonApi.Resource]` to `use Ash.Resource`. Add `json_api` block: `type "domain"`, `routes` with `base "/domains"`, `index :read`, `get :read`, `post :create`, `delete :destroy`, `patch :verify, route: "/:id/verify"`. |

### Step 2 — Add K8s cleanup to Domain's `:destroy` action

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/domain.ex` | Override `:destroy` with a `before_action` change that loads pod → resolves kubeconfig → `safe_delete` IngressRoute + Certificate. Skip if pod/namespace nil or domain never verified. Reuse the existing `resolve_kubeconfig/1` and `sanitize_domain_name/1` helpers. Add `safe_delete/4` helper (same pattern as Pod). |

### Step 3 — Simplify Pod's `teardown_custom_domains`

| File | Change |
|------|--------|
| `lib/flux_vale/domains/infrastructure/resources/pod.ex` | Remove the `safe_delete` loop from `teardown_custom_domains`. Call `Domain.destroy` (not `!`) with error handling. If destroy fails, fall back to `Repo.delete_all` to unblock pod deletion. |

### Step 4 — API tests

| File | Change |
|------|--------|
| `test/flux_vale_web/controllers/domain_api_test.exs` | **NEW** — follows `pod_api_test.exs` pattern. Tests: index (owner filtering), get (owner/non-owner), create (user_id from session, validation, MVP 1-domain-per-pod), destroy (owner, K8s cleanup via Mimic mocks, non-owner 404), verify (owner, non-owner 404). |

### Step 5 — Regenerate `types.ts`

After all platform changes compile, run `mix clean && mix compile` then `npm run generate-types` to update the frontend OpenAPI types. The `types-staleness` CI job will fail if this is stale.

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-i2q.4` (custom domain backend) — COMPLETE
- Precedes: `fluxvale-i2q.6` (domain management UI)
- Domain resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/domain.ex`
- Pod resource (JSON:API pattern): `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- JSON:API router: `apps/platform/lib/flux_vale_web/ash_json_api_router.ex`
- Phoenix router (mount point): `apps/platform/lib/flux_vale_web/router.ex` — forwarded at `/api/json/`
- API test pattern: `apps/platform/test/flux_vale_web/controllers/pod_api_test.exs`
- Domain unit tests (Mimic pattern): `apps/platform/test/flux_vale/domains/infrastructure/domain_test.exs`
- AshJsonApi routing source: `deps/ash_json_api/lib/ash_json_api/resource/resource.ex`

## Validation

- [ ] `GET /api/json/domains` returns only the authenticated user's domains
- [ ] `GET /api/json/domains?filter[pod_id]=<id>` scopes to a specific pod
- [ ] `GET /api/json/domains/:id` returns domain details for owner, 404 for non-owner
- [ ] `POST /api/json/domains` creates a domain with `user_id` from session, returns 201
- [ ] `POST` returns 400 for missing required fields or invalid domain name
- [ ] `POST` enforces MVP 1-domain-per-pod limit
- [ ] `DELETE /api/json/domains/:id` removes the domain + cleans up K8s resources (IngressRoute + Certificate)
- [ ] `DELETE` returns 404 for non-owner
- [ ] `PATCH /api/json/domains/:id/verify` triggers DNS check + cert creation
- [ ] `PATCH /api/json/domains/:id/verify` returns 404 for non-owner
- [ ] Pod destroy still works (domain records deleted, namespace deletion handles K8s cleanup)
- [ ] `mix test` passes with coverage maintained vs main
- [ ] `mix lint.ci` passes
- [ ] Dialyzer clean
- [ ] `types.ts` regenerated and committed

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-08
- **Closed at:** 2026-07-08
- **Merged via:** PR #258
- **Outcome:** Exposed Domain resource through JSON:API with 5 endpoints (index, get, create, destroy+K8s cleanup, verify). Added cross-tenant pod ownership validation. Simplified Pod's domain teardown. 533 tests, 95.63% coverage.
