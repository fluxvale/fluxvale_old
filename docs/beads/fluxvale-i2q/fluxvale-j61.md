# beads Task: j61 — Task i2q.4: Domain Management API

## Goal

REST endpoints to list, add, and remove custom domains for a pod, with ownership enforcement via Ash authorization policies.

## Context

This task exposes the `Domain` resource from `fluxvale-bwr` through the JSON:API layer. Users can manage their pod's domains without touching K8s directly.

## Decisions

- **JSON:API domain registration**: Add `Domain` to `FluxVale.Infrastructure` domain with `AshJsonApi.Domain` extension, register in `AshJsonApiRouter`
- **Actions**:
  - `read` (index) — list all domains for a pod
  - `create` — add a new custom domain (triggers CNAME validation + cert creation)
  - `destroy` — remove a custom domain + clean up Certificate CRD and K8s Secret
- **Authorization**:
  - Only the pod owner can manage its domains
  - Use `relates_to_actor_via(:pod => :user)` pattern or explicit policy
- **Routes**:
  - `GET /api/pods/:pod_id/domains`
  - `POST /api/pods/:pod_id/domains`
  - `DELETE /api/domains/:id`
- **Response format**: JSON:API standard (type: `domain`, attributes: `name`, `status`, `certificate_secret_name`)

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-bwr` (custom domain backend)
- Precedes: `fluxvale-rrg` (domain management UI)
- Router: `apps/platform/lib/flux_vale_web/ash_json_api_router.ex`
- Domain pattern: See `FluxVale.Infrastructure.Cluster` and `FluxVale.Infrastructure.Pod` for JSON:API registration examples

## Validation

- [ ] `GET /api/pods/:pod_id/domains` returns domains for that pod only
- [ ] `POST` creates a domain, triggers CNAME validation, returns 201
- [ ] `DELETE` removes the domain and cleans up K8s resources
- [ ] Unauthorized users get 403
- [ ] Tests pass with coverage maintained
- [ ] OpenAPI spec auto-updates with new endpoints

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
