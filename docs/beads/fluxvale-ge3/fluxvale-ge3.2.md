# beads Task: ge3.2 — Personal org provisioning on signup

## Goal
Automatically provision a personal Organization for every user at signup (both OIDC registration and dev-login), so that every actor has an org for billing/ownership from their very first session.

## Context
This is child `.2` of the **Accounts & Organizations** epic (`fluxvale-ge3`). It depends on `.1` (the Organization resource + access model). Without provisioning, a user would have no org, so the Billing Wallet (`fluxvale-bzf.1`) would have nothing to attach to — which is why `bzf.1` depends on this task.

## Decisions
- **Schema (no `kind` column):** the Organization resource shipped by `.1` has only `name`, `slug`, and timestamps — there is **no** `personal`/`team` discriminator. A "personal org" is modeled purely as an Organization that has a single `:owner` Membership (the registering user). Provisioning must create **both** the Organization and its owner Membership.
- **Provisioning hook (resolved):** a single orchestration function `FluxVale.Accounts.provision_personal_org/1` (domain-level) wired into both signup paths:
  - **OIDC:** a change module `FluxVale.Identity.Changes.ProvisionPersonalOrg` (an `after_action` hook) added to the `register_with_authentik` action. AshAuthentication invokes that action internally during the OIDC callback, so the action's own changes are the only hook point. The `after_action` runs inside the registration transaction → org+membership creation is **atomic with user creation**.
  - **Dev-login:** an explicit call to `Accounts.provision_personal_org/1` after `find_or_create_dev_user/0` in `AuthController` (dev-login is dev-only, so a separate transaction is acceptable).
  - **Generic `:create` is NOT modified** — provisioning is a signup-flow concern, not arbitrary user creation. This keeps existing test fixtures (which use generic `:create` via `build_user/1`) from spuriously creating orgs.
- **Org name/slug derivation:** both `name` and `slug` are set to `user.username`. The username is unique (`unique_username` identity) and already matches the org slug regex (`^[a-z0-9][a-z0-9-]*[a-z0-9]$`), so both org identities (`unique_slug`, `unique_name`) are satisfied trivially — no collision between two users' personal orgs.
- **Authorization (system operation):** the Membership `create` policy is `forbid_if always()` (`membership.ex:59-61`), so provisioning runs with `authorize?: false`. This is intentional — only the signup flow grants membership.
- **Idempotency:** `provision_personal_org/1` guards on "user already owns an org" (query owner memberships, `authorize?: false`) and no-ops if so. This is correct whether the OIDC `after_action` fires on create only or on both create+upsert-update (belt-and-suspenders).
- **Transactional:** OIDC provisioning is atomic with user creation (same transaction). Dev-login provisioning is a separate transaction (dev-only).
- **No schema/migration change:** Organization + Membership tables already exist from `.1`. No `ash.codegen`, no migration. No public attribute/relationship is added to User, so no OpenAPI `types.ts` churn expected (will verify with a clean build during the quality gate).

## Scope Boundaries
**In scope:** personal-org creation wired into OIDC register + dev-login, idempotent under upsert, tests for both paths.
**Out of scope:** team org creation flows, invitations, UI.

## References
- Parent epic: `fluxvale-ge3`
- Depends on: `fluxvale-ge3.1` (Organization resource + access model), `fluxvale-ge3.3` (username on User)
- Blocks: `fluxvale-bzf.1` (Wallet/ledger)
- Org resource: `apps/platform/lib/flux_vale/domains/accounts/resources/organization.ex` (no `kind` attribute)
- Membership resource (policy-forbidden create → `authorize?: false`): `apps/platform/lib/flux_vale/domains/accounts/resources/membership.ex`
- OIDC signup action: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` (`register_with_authentik`, change `SetUserFromOidc`)
- Dev-login: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex` (`find_or_create_dev_user/0`, `dev_routes: true` in test)
- Provisioning pattern preview: `test/flux_vale/domains/accounts/organization_test.exs` `create_org_for_user/2`

## Implementation files (planned)
- `apps/platform/lib/flux_vale/domains/accounts.ex` — add `provision_personal_org/1` (+ `provision_personal_org!/1`)
- `apps/platform/lib/flux_vale/domains/identity/changes/provision_personal_org.ex` — new change module (after_action)
- `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` — add `change ProvisionPersonalOrg` to `register_with_authentik`
- `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex` — call provisioning in `find_or_create_dev_user/0`
- `apps/platform/test/flux_vale/domains/accounts/provisioning_test.exs` — new: unit-test the orchestration (create + idempotency)
- extend `apps/platform/test/flux_vale/domains/identity/user_username_test.exs` (or new OIDC provisioning test) — org provisioned on register, not duplicated on upsert
- dev-login provisioning test

## Validation
- ✅ `provision_personal_org/1` creates org + owner membership named after `user.username`; idempotent on second call (`provisioning_test.exs`).
- ✅ OIDC registration provisions exactly one personal org; re-registration (upsert) does not duplicate (`oidc_provisioning_test.exs`).
- ✅ Dev-login provisions exactly one org for the dev user; repeated login does not duplicate (`auth_controller_test.exs`).
- ✅ `mix compile --warnings-as-errors`, `mix lint.ci`, `mix dialyzer` clean.
- ✅ `MIX_ENV=test mix coveralls.json` green — 95.49% (main 93.64%, +1.85%); accounts.ex 100%; patch clean.
- ✅ Clean rebuild → `npm run generate-types` shows no `types.ts` churn (no Ash attribute/relationship changed).

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-08
- **Merged via:** PR #259
- **Outcome:** Personal Organization + owner Membership now auto-provisioned at every signup (OIDC `register_with_authentik` via an `after_action` change, and dev-login). Idempotent under upsert; atomic via a single managed-relationship create; `authorize?: false` (system-only). This completes the `ge3` epic and unblocks the billing Wallet (`fluxvale-bzf.1`).
