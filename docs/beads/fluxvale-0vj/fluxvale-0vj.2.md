# beads Task: 0vj.2 — Configure Authentik for FluxVale

## Goal

Authentik configured with FluxVale-specific application, OIDC provider, user flows, groups, and branding.

## Context

Authentik is deployed (`0vj.1`) but not yet configured. This task sets up the Authentik application that Phoenix will use for OIDC, along with user flows (signup, login, password reset, email verification), user groups for future RBAC, and SMTP for sending verification emails.

This is configuration work done through the Authentik admin UI or API — no Phoenix or React code changes.

## Decisions

- **Single Authentik application** for FluxVale to start. Additional applications (FlagSmith, Grafana) will be configured in their respective epics.
- **Auth methods**: email/password only for now. Google OAuth deferred to a future task.
- **User groups**: `admins` and `customers` for future RBAC. Start simple, add more groups as needed.
- **SMTP**: reuse the same email provider Phoenix currently uses (Postmark).
- **Branding**: minimal FluxVale styling on the login page — logo, colors, copy.
- **IaC**: use the [Authentik Terraform provider](https://registry.terraform.io/providers/goauthentik/authentik/latest) for all configuration. No manual UI setup — everything is version-controlled and reproducible.

## Steps

1. Add Authentik Terraform provider to the infra stack
2. Configure SMTP (Postmark) for verification/password-reset emails
3. Set up user flows: signup (email/password), login, password reset, email verification
4. Create user groups: `admins`, `customers`
5. Create OIDC provider and FluxVale application with redirect URIs
6. Brand the login page with FluxVale styling
7. `tofu apply` and verify the full signup → login → password reset flow

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.1` (Authentik must be deployed first)
- Authentik Terraform provider: https://registry.terraform.io/providers/goauthentik/authentik/latest
- Authentik OIDC setup: https://docs.goauthentik.io/docs/applications/
- Current email provider: Postmark (see `apps/platform/config/runtime.exs`)

## Validation

- [ ] Authentik Terraform provider configured and applies cleanly
- [ ] OIDC provider configured with correct redirect URIs
- [ ] Signup flow supports email/password
- [ ] Login flow authenticates and returns OIDC tokens
- [ ] Password reset flow sends email and completes
- [ ] Email verification flow works
- [ ] User groups `admins` and `customers` exist
- [ ] Login page shows FluxVale branding

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
