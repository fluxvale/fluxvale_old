# beads Task: ge3.2 — Personal org provisioning on signup

## Goal
Automatically provision a personal Organization for every user at signup (both OIDC registration and dev-login), so that every actor has an org for billing/ownership from their very first session.

## Context
This is child `.2` of the **Accounts & Organizations** epic (`fluxvale-ge3`). It depends on `.1` (the Organization resource + access model). Without provisioning, a user would have no org, so the Billing Wallet (`fluxvale-bzf.1`) would have nothing to attach to — which is why `bzf.1` depends on this task.

## Decisions
- **Schema (no `kind` column):** the Organization resource shipped by `.1` has only `name`, `slug`, and timestamps — there is **no** `personal`/`team` discriminator. A "personal org" is modeled purely as an Organization that has a single `:owner` Membership (the registering user). Provisioning must create **both** the Organization and its owner Membership.
- **Provisioning hook:** auto-create the org + membership as part of user registration — **named after the user** (GitHub-style), with `name`/`slug` derived from the user's identity (e.g. the `username` added in `.3`, falling back to email local-part). Implementation point TBD during planning — either an `after_action` hook on the User `register_with_authentik` action, a shared change module, or the dev-login path. Must cover both OIDC register and dev-login.
- **Authorization (system operation):** the Membership `create` policy is `forbid_if always()` (`membership.ex:59-61`), so provisioning must run with `authorize?: false`. This is intentional — only the signup flow grants membership.
- **Idempotency:** provisioning must not duplicate if registration is an upsert (OIDC `register_with_authentik` is `upsert? true`). Guard on the user already owning an org, or rely on the upsert path skipping create.
- **Transactional:** org + membership creation should be atomic with user creation where feasible.

## Scope Boundaries
**In scope:** personal-org creation wired into OIDC register + dev-login, idempotent under upsert, tests for both paths.
**Out of scope:** team org creation flows, invitations, UI.

## References
- Parent epic: `fluxvale-ge3`
- Depends on: `fluxvale-ge3.1` (Organization resource + access model), `fluxvale-ge3.3` (username on User)
- Blocks: `fluxvale-bzf.1` (Wallet/ledger)
- Org resource: `apps/platform/lib/flux_vale/domains/accounts/resources/organization.ex` (no `kind` attribute)
- Membership resource (policy-forbidden create → `authorize?: false`): `apps/platform/lib/flux_vale/domains/accounts/resources/membership.ex`
- Signup hooks: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` (`register_with_authentik`, dev-login)

## Validation
_To be completed during implementation._
- New OIDC user has exactly one personal org after registration.
- Dev-login user has exactly one personal org.
- Re-running registration (upsert) does NOT create a second org.
- Tests green.

## Completion
- **Status:** Not started.
