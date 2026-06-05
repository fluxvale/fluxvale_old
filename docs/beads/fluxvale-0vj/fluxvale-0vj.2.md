# beads Task: nna.2 — Configure Authentik for FluxVale

## Goal

Authentik configured with FluxVale-specific application, OIDC provider, user flows, groups, and branding.

## Context

Authentik is deployed (`nna.1`) but not yet configured. This task sets up the Authentik application that Phoenix will use for OIDC, along with user flows (signup, login, password reset, email verification), user groups for future RBAC, and SMTP for sending verification emails.

This is configuration work done through the Authentik admin UI or API — no Phoenix or React code changes.

## Decisions

- **Single Authentik application** for FluxVale to start. Additional applications (FlagSmith, Grafana) will be configured in their respective epics.
- **Auth methods**: email/password + Google OAuth. No magic links (Authentik does not support them natively).
- **User groups**: `admins` and `customers` for future RBAC. Start simple, add more groups as needed.
- **SMTP**: reuse the same email provider Phoenix currently uses (Postmark).
- **Branding**: minimal FluxVale styling on the login page — logo, colors, copy.

## Steps

1. Create FluxVale application in Authentik
2. Configure OIDC provider (client ID, secret, redirect URIs)
3. Configure Google OAuth as a social login source
4. Set up user flows: signup (email/password + Google), login, password reset, email verification
4. Create user groups: `admins`, `customers`
5. Configure email backend (SMTP via Postmark)
6. Brand the login page with FluxVale styling
7. Test the full signup → login → password reset flow manually

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.1` (Authentik must be deployed first)
- Authentik OIDC setup: https://docs.goauthentik.io/docs/applications/
- Current email provider: Postmark (see `apps/platform/config/runtime.exs`)

## Validation

- [ ] Google OAuth configured as social login source
- [ ] OIDC provider configured with correct redirect URIs
- [ ] Signup flow supports email/password and Google OAuth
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
