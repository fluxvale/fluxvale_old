# beads Task: nna.4 — Map OIDC Claims to User Resource

## Goal

Users are created/looked up from OIDC claims on first login. Just-in-time user provisioning.

## Context

The OAuth2 callback (`nna.3`) receives OIDC tokens with claims (sub, email, name). Phoenix needs to map these claims to the existing `User` resource — creating a new user on first login or looking up an existing one on subsequent logins.

This requires a migration to add an `oidc_sub` attribute to the `User` resource, and logic in the callback to handle user creation/lookup.

## Decisions

- **`oidc_sub` attribute**: maps to Authentik's `sub` claim (unique, stable identifier). This is the primary link between Authentik users and FluxVale users.
- **Just-in-time provisioning**: user is created on first OIDC login, not pre-provisioned. This is the standard OIDC pattern.
- **Email as secondary lookup**: if a user already exists with the same email but no `oidc_sub`, link them (handles migration of existing users).

## Steps

1. Add `oidc_sub` attribute to `User` resource (string, unique)
2. Generate and run migration
3. Add `upsert_from_oidc/1` function to User resource (create or lookup by `oidc_sub`, fallback to email)
4. Call `upsert_from_oidc` in the OAuth2 callback after token exchange
5. Add tests for user creation, lookup, and email-based linking

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.6` (OAuth2 callback must exist)
- User resource: `apps/platform/lib/flux_vale/domains/accounts/resources/user.ex`
- Auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`

## Validation

- [ ] `oidc_sub` column exists on users table
- [ ] First OIDC login creates a new user with correct claims
- [ ] Subsequent OIDC logins find existing user by `oidc_sub`
- [ ] Existing user with matching email gets linked (migration path)
- [ ] Tests cover creation, lookup, and email-linking cases

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
