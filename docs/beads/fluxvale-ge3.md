# beads Epic: ge3 — Accounts & Organizations (personal-org ownership foundation)

## Goal
Introduce Organizations as the ownership entity for platform resources (wallets first, eventually pods/apps), with a **personal organization auto-created for every user at signup**. This establishes the model the Billing epic (`fluxvale-bzf`) depends on, and satisfies the "account-migration-ready" requirement by making the Organization the billing owner from day one — so there is no future migration when B2B/team accounts arrive.

## Context
Billing (`fluxvale-bzf`) was originally scoped as per-User wallets. During planning we decided that the cleanest "Account-migration-ready" path is the GitHub-style personal-account model: every user gets a personal Organization on signup that owns their resources. B2C launch = personal orgs (single member, no invitations); B2B = team orgs (multi-member) — the same model, extended later. This avoids a painful User→Account wallet migration entirely.

This epic is the prerequisite. The Billing epic `fluxvale-bzf` (and specifically `fluxvale-bzf.1` Wallet/Credit-ledger) depends on it.

## Decisions
- **Personal-account model:** every user owns a personal Organization from signup. This is the single ownership edge billing builds on.
- **Billing owner = Organization:** `fluxvale-bzf.1` (Wallet) repointed to `belongs_to :organization` (its description updated). No future User→Account migration required.
- **Domain name:** `FluxVale.Accounts` (separate from Identity; organizations/memberships are an account/ownership concern).
- **Access model:** to be decided during `.1` planning — `Membership` join table (forward-compatible with teams from day one) vs. `Organization.owner_user_id` only (additive later).

## Scope
**In scope (B2C launch):**
- `FluxVale.Accounts` domain with an `Organization` resource (`name`, `slug`) — **no `kind` column** (GitHub-style; an org is an org, the user's default is named after them).
- A user→org access model so policies can resolve "which orgs can this actor act on".
- Auto-provisioning of a personal organization on user signup (OIDC register + dev-login).
- Policies: an actor may access organizations they belong to.

**Out of scope (deferred to later epics/tasks):**
- Team orgs, invitations, and roles beyond owner.
- Repointing existing user-owned resources (Pods, Apps) to Organizations.
- Org-switching UI and an orgs listing API (only added if a consuming feature needs it).

## Sub-task Breakdown
| Issue | Task | Phase | Depends on |
|-------|------|-------|------------|
| fluxvale-ge3.1 | Organization resource + access model (`FluxVale.Accounts` domain, `Organization` resource, user→org access, migration, policies, tests) | enabler | — |
| fluxvale-ge3.2 | Personal org provisioning on signup (OIDC register + dev-login auto-create) | body | ge3.1 |

## Dependency Graph
```
ge3.2 (provisioning) ──► ge3.1 (model)
bzf   (Billing epic)  ──► ge3   (this epic)
bzf.1 (Wallet/ledger) ──► ge3.2
```

## References
- Dependent epic: `fluxvale-bzf` (Phase 1.5: Billing & Payments)
- Dependent task: `fluxvale-bzf.1` (Billing foundation: Wallet + Credit/Ledger)
- Domain patterns: `apps/platform/lib/flux_vale/domains/catalog.ex`, `infrastructure.ex`
- User resource (signup hook target): `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`

## Validation
- `bd children fluxvale-ge3` lists 2 children.
- `bd dep cycles` reports no cycles.
- Billing epic shows this epic as a dependency.
- `bzf.1` description reflects Organization as the wallet owner.

## Completion
- **Status:** In progress — 2/3 children closed (66%).
- ge3.1 ✓ closed — Organization + Membership resources shipped (`Accounts` domain).
- ge3.3 ✓ closed — username added to User.
- ge3.2 ◐ in_progress — personal-org provisioning on signup.
- **Doc hygiene:** PR #256 corrected stale `kind` column references in the ge3.2 task doc and this epic's beads description (the `Organization` resource has no `kind` attribute).
