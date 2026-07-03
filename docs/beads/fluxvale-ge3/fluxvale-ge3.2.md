# beads Task: ge3.2 — Personal org provisioning on signup

## Goal
Automatically provision a personal Organization for every user at signup (both OIDC registration and dev-login), so that every actor has an org for billing/ownership from their very first session.

## Context
This is child `.2` of the **Accounts & Organizations** epic (`fluxvale-ge3`). It depends on `.1` (the Organization resource + access model). Without provisioning, a user would have no org, so the Billing Wallet (`fluxvale-bzf.1`) would have nothing to attach to — which is why `bzf.1` depends on this task.

## Decisions
- **Provisioning hook:** auto-create a personal org as part of user registration. Implementation point TBD during planning — either an `after_action` hook on the User `register_with_authentik` action, a shared change module, or the dev-login path. Must cover both OIDC register and dev-login.
- **Personal org shape:** `kind: :personal`, `name` derived from the user (e.g. "<email>'s workspace" or a sensible default), `slug` derived uniquely. The registering user becomes the owner/member.
- **Idempotency:** provisioning must not duplicate if registration is an upsert (OIDC `register_with_authentik` is `upsert? true`).
- **Transactional:** org creation should be atomic with user creation where feasible.

## Scope Boundaries
**In scope:** personal-org creation wired into OIDC register + dev-login, idempotent under upsert, tests for both paths.
**Out of scope:** team org creation flows, invitations, UI.

## References
- Parent epic: `fluxvale-ge3`
- Depends on: `fluxvale-ge3.1` (Organization resource + access model)
- Blocks: `fluxvale-bzf.1` (Wallet/ledger)
- Signup hooks: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` (`register_with_authentik`, dev-login)

## Validation
_To be completed during implementation._
- New OIDC user has exactly one personal org after registration.
- Dev-login user has exactly one personal org.
- Re-running registration (upsert) does NOT create a second org.
- Tests green.

## Completion
- **Status:** Not started.
