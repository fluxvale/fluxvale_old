# beads Task: 0vj.11 — User Flows + Groups

## Goal

Configure custom enrollment and authentication flows (email/password signup, login, password reset, email verification) via Terraform. Create `admins` and `customers` groups for future RBAC.

## Context

The Terraform provider is set up (0vj.9). Authentik ships with default flows, but we need to customize them for FluxVale's use case — specifically email verification on signup and password reset flows that send via the SMTP configured in 0vj.9.

## Decisions

- **Auth method**: email/password only. Google OAuth deferred to a future task.
- **Flows**: customize Authentik's default flows rather than creating from scratch. Override the enrollment flow to require email verification.
- **Groups**: `admins` and `customers`. Admins get platform access; customers are self-service users. Actual RBAC enforcement happens in Phoenix later.
- **Email verification**: required during signup. User cannot log in until email is verified.
- **Environment separation**: Duplicate flows per environment (production + staging) to use separate Postmark SMTP credentials. Each BWS project has its own `postmark-api-key` and `postmark-sender-email`.
- **DRY Terraform**: Use `locals` + `for_each` to define flow structure once, instantiated for both environments. No copy-paste duplication.
- **SMTP per env**: Each `authentik_stage_email` resource gets its own Postmark credentials matching its environment. Production flows use production Postmark; staging flows use staging Postmark.
- ⚠️ **Live server execution required** — must ask for permission before `tofu apply` against id.fluxvale.com (see AGENTS.md Live Server Execution Rule).

## Steps

1. Add Terraform variables for Postmark SMTP credentials (per environment, sourced from BWS)
2. Create `admins` and `customers` groups via Terraform (shared across environments)
3. Create DRY flow + stage resources using `locals` + `for_each` per environment:
   - Enrollment flow (email/password + email verification)
   - Authentication (login) flow (email/password)
   - Password reset flow (email with reset link)
   - Email verification flow (resend/process verification)
4. Create `authentik_stage_email` resources with per-env Postmark SMTP config
5. Bind flows to production and staging applications
6. `tofu fmt`, `tofu validate`, `tofu plan`
7. Get user permission before `tofu apply`
8. Test signup → email verification → login → password reset flow manually

## References

- Parent: `fluxvale-0vj.2`
- Depends on: `fluxvale-0vj.9` (provider + SMTP must be working for email flows)
- Authentik flows docs: https://docs.goauthentik.io/docs/flow/
- Authentik Terraform flow resources: https://registry.terraform.io/providers/goauthentik/authentik/latest/docs/resources/flow

## Validation

- [x] `admins` and `customers` groups created
- [x] Signup flow: user can register with email/password
- [x] Email verification: user receives verification email and must verify before login
- [x] Login flow: email/password authentication works
- [x] Password reset: user receives reset email and can set new password
- [x] `tofu plan` shows zero drift after apply
- [x] CI passes on PR #121

## Completion

- **Status:** Complete
- **Claimed at:** 2026-06-07
- **Closed at:** 2026-06-07
- **Merged via:** PR #121
- **Outcome:** All flows and groups configured via TF. Provider pinned to v2025.2.0 to match Authentik server v2025.2.4 (fixes token_expiry type mismatch). 8 flows, 6 email stages, 2 groups, all flow-stage bindings and OAuth2 provider updates applied with zero drift.
