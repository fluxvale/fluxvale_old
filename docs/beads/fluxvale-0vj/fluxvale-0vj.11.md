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

## Steps

1. Create `admins` and `customers` groups via Terraform
2. Customize enrollment flow: email/password signup + email verification step
3. Customize authentication (login) flow: email/password
4. Customize password reset flow: send email with reset link
5. Customize email verification flow if overriding defaults
6. `tofu plan`, `tofu apply`
7. Test signup → email verification → login → password reset flow manually

## References

- Parent: `fluxvale-0vj.2`
- Depends on: `fluxvale-0vj.9` (provider + SMTP must be working for email flows)
- Authentik flows docs: https://docs.goauthentik.io/docs/flow/
- Authentik Terraform flow resources: https://registry.terraform.io/providers/goauthentik/authentik/latest/docs/resources/flow

## Validation

- [ ] `admins` and `customers` groups created
- [ ] Signup flow: user can register with email/password
- [ ] Email verification: user receives verification email and must verify before login
- [ ] Login flow: email/password authentication works
- [ ] Password reset: user receives reset email and can set new password

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
