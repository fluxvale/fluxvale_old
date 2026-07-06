# beads Task: ge3.1 — Organization resource + access model

## Goal
Establish the `FluxVale.Accounts` domain with an `Organization` resource and a `Membership`-based user→org access model, registered in `config.exs`. This is the enabler that personal-org provisioning (ge3.2) and the Billing Wallet (fluxvale-bzf.1) build on.

## Context
Child `.1` (enabler) of the **Accounts & Organizations** epic (`fluxvale-ge3`). We adopted the personal-account model: every user owns an Organization that owns their resources. This task creates the Organization data model + access policy so downstream work can attach resources (wallets) to an org and authorize actors against it. No frontend consumes this yet — it is a backend domain model + policies + tests.

## Decisions

### Access model: `Membership` join table (chosen)
A `Membership` join (`user_id`, `organization_id`, `role`) rather than a bare `Organization.owner_user_id`. Rationale: it is consistent with the epic's "no future migration" philosophy — when team orgs arrive, we just allow more members in an existing table (no schema change, only invitation business logic). The alternative (`owner_user_id`) would require adding a new memberships table + policy refactor later.

Concretely:
- `Organization has_many :memberships` + `many_to_many :members, through: :memberships` (many-to-many to `User`).
- Policy uses `relates_to_actor_via(:members)` — an actor may read orgs they belong to. `Organization.read!(actor: user)` is then auto-scoped to the user's orgs.
- **No reverse `has_many :memberships` on `User`.** The Organization access policy resolves via `Organization → members → User`, so the User-side relationship is unneeded (YAGNI). It was also dropped because adding it opened an OpenAPI traversal path that dragged `Organization` into the regenerated `types.ts` (see OpenAPI note below).

### Domain: no JSON:API exposure in this task
`FluxVale.Accounts` is registered **without** `AshJsonApi.Domain`, and `Organization`/`Membership` have **no** `AshJsonApi.Resource` extension. Rationale: nothing consumes an organizations API yet; JSON:API routes/types get added when a consumer (orgs listing endpoint, or billing frontend `bzf.7`) needs them.

### OpenAPI / `types.ts` (staleness CI)
`apps/web/src/api/types.ts` is **unchanged** by this PR. Although adding `FluxVale.Accounts` to `ash_domains` makes `Organization`/`Membership` eligible for the OpenAPI sweep, they are only emitted when *reachable* from the JSON:API router's domains (`Infrastructure`/`Catalog`). The reachability path would have been `Pod → User → Membership → Organization` — but we deliberately did **not** add a reverse `has_many :memberships` on `User`, so the path is broken and `Organization` never enters the spec. Verified: a clean rebuild produces a `types.ts` byte-identical to `main`. (Adding a User→Memberships relationship later would re-open the path and require a `types.ts` regen at that point.)

### Organization resource shape
- `uuid_primary_key :id`; `name` (`:string`, not null); `slug` (`:string`, not null); timestamps.
- **No `kind` column** — GitHub-style. An organization is just an organization; personal-vs-team is not modeled. The user's default org is simply the one created at signup and named after them (naming/provisioning is ge3.2's concern). When team orgs arrive later, membership/invitation state distinguishes them, not a stored flag.
- Identities: unique `slug`, unique `name`.
- Validation: slug format `^[a-z0-9][a-z0-9-]*[a-z0-9]$` (matches existing `cluster`/`category` convention).
- code_interface: `create`, `read`, `get_by_id`, `get_by_slug`, `destroy`.

### Membership resource shape
- `uuid_primary_key :id`; `role` (`:owner | :member`, default `:owner`); timestamps.
- `belongs_to :organization`, `belongs_to :user`.
- Identity: unique `[organization_id, user_id]` (a user appears at most once per org).
- code_interface: `create` (used by provisioning in ge3.2).

### Policies
- `Organization`: `action_type(:read)` → `authorize_if relates_to_actor_via(:members)`; `action_type(:create)` → `authorize_if actor_present()`; update/destroy restricted to members (NOTE: role-aware gating deferred — every membership is `:owner` today, so this is safe until team invitations land).
- `Membership`: read via `relates_to_actor_via([:organization, :members])`; **`action_type(:create)` AND `action_type(:destroy)` → `forbid_if always()`** — membership create/destroy are system operations (signup provisioning in ge3.2 runs with `authorize?: false`; org/user teardown likewise). Forbidding actor-driven create closes a privilege-escalation path; forbidding actor-driven destroy closes the symmetric gap (otherwise any member could remove any other member/owner). "Leave org" / role-based removal arrive with team invitations. Both locked in by tests.
- `memberships.user_id` has a standalone index (the composite identity leads on `organization_id`; the Organization read policy resolves via `user_id`).

## File Plan (estimated ~7 files)
| File | Action |
|------|--------|
| `apps/platform/lib/flux_vale/domains/accounts.ex` | new — `FluxVale.Accounts` domain (no JSON:API ext) |
| `apps/platform/lib/flux_vale/domains/accounts/resources/organization.ex` | new — Organization resource |
| `apps/platform/lib/flux_vale/domains/accounts/resources/membership.ex` | new — Membership join resource |
| `apps/platform/config/config.exs` | edit — add `FluxVale.Accounts` to `ash_domains` |
| `apps/platform/priv/repo/migrations/<ts>_add_accounts_domain.exs` | generated via `mix ash.codegen` |
| `apps/platform/priv/resource_snapshots/...` | generated snapshots |
| `apps/platform/test/flux_vale/domains/accounts/organization_test.exs` | new — tests |

## Scope Boundaries
**In scope:** Accounts domain, Organization + Membership resources, user→org access model, migration (via `mix ash.codegen`, reviewed per AGENTS.md), policies, unit tests.
**Out of scope:** provisioning on signup (ge3.2), team orgs, invitations, roles beyond owner/member, repointing Pods/Apps to orgs, JSON:API exposure, frontend types.

## References
- Parent epic: `fluxvale-ge3`
- Followed by: `fluxvale-ge3.2` (provisioning)
- Billing consumer: `fluxvale-bzf.1` (Wallet/ledger, blocked by ge3.2)
- Domain patterns: `apps/platform/lib/flux_vale/domains/catalog.ex`, `infrastructure.ex`
- Resource patterns: `cluster.ex` (slug validation, policies), `pod.ex` (`belongs_to :user`, policy `relates_to_actor_via(:user)`)
- User resource: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`
- Config: `apps/platform/config/config.exs:65` (`ash_domains`)

## Validation
- Create org + membership linking a user; `Organization.read!(actor: user)` returns the org; a non-member gets none / is forbidden. ✅ (7 tests green)
- Identity uniqueness (slug, name) and `[organization_id, user_id]` uniqueness enforced. ✅
- Slug format validation rejects bad slugs. ✅
- Domain compiles; `config.exs` `ash_domains` includes `FluxVale.Accounts`. ✅
- `mix ash.codegen` migration reviewed — codegen tried to make `pods.cluster_id/port/image` nullable (derived-field guardrail drift); those alters were stripped from the migration and the generated pods snapshot deleted per AGENTS.md "Intentional Snapshot Omission". ✅
- `mix compile --warnings-as-errors`, `mix lint.ci`, `mix dialyzer` (0 errors), `mix coveralls.json` (477 tests, 0 failures). ✅
- Coverage: 95.14% (main baseline 93.64%, +1.50%). ✅
- `types.ts` unchanged (Organization stays out of the OpenAPI spec sweep while unreachable from the router's domains). ✅
- CI all green on PR #246. ✅

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-03
- **Closed at:** 2026-07-06
- **Merged via:** PR #246
- **Outcome:** `FluxVale.Accounts` domain with `Organization` + `Membership` resources, member-scoped policies, `user_id` index, and the signup-provisioning-ready access model. Automated reviews (general + Ash-conventions) found and we fixed a privilege-escalation gap on `Membership.create` and its symmetric `:destroy` gap — both now `forbid_if always()` (system-only; provisioning uses `authorize?: false`).
- **Automated review:** create/destroy actor-driven membership now forbidden; `user_id` index added; role-aware update/destroy gating deferred with a NOTE (safe today — only `:owner` memberships exist).
