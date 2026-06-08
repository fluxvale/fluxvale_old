# beads Task: 0vj.8 — Map OIDC Claims to User Resource

## Goal

Store the Authentik `sub` claim on the User resource so logins are linked by OIDC identity, not just email.

## Context

Task `0vj.6` already added the OIDC strategy (`authentik`) to the User resource with a `register_with_authentik` action. That action currently upserts by email (`upsert_identity: :unique_email`). This works for new-user creation, but doesn't store the OIDC `sub` claim — meaning we can't distinguish two different Authentik accounts that share an email, and we lose the stable OIDC identifier.

**Simplification: No migration path needed.** We haven't launched yet and have zero production users. There's nobody to migrate from magic links. This means:

- No email-based linking logic
- No dual-lookup (by `oidc_sub` then email fallback)
- No data migration scripts
- We can switch the upsert identity from `:unique_email` to `:unique_oidc_sub` directly

## Decisions

1. **Add `oidc_sub` attribute** (string, unique, not null for OIDC-created users). Maps to Authentik's `sub` claim — the canonical stable identifier for an OIDC subject.
2. **New identity `:unique_oidc_sub`** on `[:oidc_sub]`. Replace `upsert_identity: :unique_email` with `upsert_identity: :unique_oidc_sub` in the `register_with_authentik` action. This ensures:
   - First login: creates user with email + `oidc_sub`
   - Subsequent logins: finds user by `oidc_sub` (even if email changed in Authentik)
3. **Keep `:unique_email` identity** — still useful as a data integrity constraint, but no longer used for OIDC upsert.
4. **Update `register_with_authentik` change** to extract `sub` from `user_info` and set it on the `oidc_sub` attribute, alongside the existing email/`confirmed_at` logic.
5. **No `upsert_from_oidc` function needed** — AshAuthentication's OIDC strategy already calls `register_with_authentik` automatically during the callback. We just need the action to store `sub`.

## Steps

1. Add `oidc_sub` attribute to User resource (`:string`, `allow_nil?: true` — existing dev/seed users won't have it)
2. Add `:unique_oidc_sub` identity on `[:oidc_sub]` (with `nils_distinct?: true` so users without OIDC don't collide)
3. Generate and run migration (`mix ash.generate_migrations flux_vale.identity.User`)
4. Update `register_with_authentik` action:
   - Change `upsert_identity` from `:unique_email` to `:unique_oidc_sub`
   - In the change function, extract `user_info["sub"]` and set it as `oidc_sub`
5. Update existing tests in `auth_plug_test.exs` to verify `oidc_sub` is set correctly
6. Add test case: user's email can change in Authentik and the same `oidc_sub` still maps to the correct user

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.6` (OAuth2 callback — done)
- User resource: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`
- Auth plug (handles OIDC callback): `apps/platform/lib/flux_vale_web/plugs/auth_plug.ex`
- Existing OIDC tests: `apps/platform/test/flux_vale_web/plugs/auth_plug_test.exs`
- Secrets module: `apps/platform/lib/flux_vale/domains/identity/secrets.ex`

## Validation

- [x] `oidc_sub` column exists on users table
- [x] `unique_oidc_sub` identity enforced at DB level
- [x] First OIDC login creates user with correct `oidc_sub` and email
- [x] Subsequent OIDC login finds existing user by `oidc_sub` (not email)
- [x] Email changes in Authentik don't create duplicate users
- [x] Tests cover creation, lookup, and email-change scenarios

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-08
- **Closed at:** 2026-06-08
- **Merged via:** PR #124
- **Outcome:** Added `oidc_sub` attribute and `unique_oidc_sub` identity to User resource. Switched upsert from email to oidc_sub. Extracted OIDC claims logic into `SetUserFromOidc` change module. Explicit `upsert_fields` ensures email and confirmed_at update on re-login. 23 tests (3 new) covering creation, lookup, email change, and rejection of nil/empty sub claims.
