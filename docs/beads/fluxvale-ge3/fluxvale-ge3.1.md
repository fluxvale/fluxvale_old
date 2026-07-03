# beads Task: ge3.1 — Organization resource + access model

## Goal
Establish the `FluxVale.Accounts` domain with an `Organization` resource and a user→org access model, registered in `config.exs` alongside the existing Identity/Catalog/Infrastructure domains. This is the enabler that personal-org provisioning (ge3.2) and the Billing Wallet (fluxvale-bzf.1) build on.

## Context
This is child `.1` (enabler) of the **Accounts & Organizations** epic (`fluxvale-ge3`). Billing was originally per-User; we've adopted the personal-account model where every user owns an Organization that owns their resources. This task creates the Organization data model and the access policy mechanism so downstream work can attach resources (wallets) to an org and authorize actors against it.

## Decisions
- **Domain name:** `FluxVale.Accounts` (separate from Identity; organizations/memberships are an account/ownership concern).
- **Organization attributes:** `uuid_primary_key`, `kind` (`:personal | :team`, default `:personal`), `name` (string), `slug` (string), timestamps. Identities: unique slug, unique name.
- **Access model (TO CONFIRM during this task's planning):** either a `Membership` join table (`user_id`, `organization_id`, `role`) that is forward-compatible with team orgs, or a simpler `Organization.owner_user_id` relation that is additive later. Lean toward `Membership` to honor the "no future migration" philosophy, but surface the trade-off in the task-planning doc.
- **Policies:** actor may read/access organizations they are a member of (`relates_to_actor_via(:members)` or `owner_user` equivalent). System/internal actions (e.g. provisioning) bypass authorization.
- **JSON:API:** expose minimal routes consistent with existing resources (get/index), scoped by authorization.

## Scope Boundaries
**In scope:** Accounts domain, Organization resource, user→org access model, migration (via `mix ash.codegen`), policies, unit tests.
**Out of scope:** provisioning on signup (ge3.2), team orgs, invitations, roles beyond owner, repointing Pods/Apps.

## References
- Parent epic: `fluxvale-ge3`
- Followed by: `fluxvale-ge3.2` (provisioning)
- Billing consumer: `fluxvale-bzf.1` (Wallet/ledger, blocked by ge3.2)
- Domain patterns: `apps/platform/lib/flux_vale/domains/catalog.ex`, `infrastructure.ex`
- User resource: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`

## Validation
_To be completed during implementation._
- Create an organization, relate a user, policy authorizes the member and denies a non-member.
- Domain compiles; `config.exs` `ash_domains` includes `FluxVale.Accounts`.
- `mix ash.codegen` migration + snapshot committed; tests green.

## Completion
- **Status:** Not started.
