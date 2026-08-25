# fluxvale-t6n: Fix missing PHX_HOST in staging/production causing broken magic links

## Goal
Add the `PHX_HOST` environment variable to the Phoenix platform deployment in both staging and production so that URL generation, magic links, and health checks use the correct domain instead of defaulting to `example.com`.

## Context
User reported that sending emails in production "didn't work." Investigation revealed two issues:

1. **Postmark account pending approval**: Both staging and production Postmark servers are in "pending approval" status, meaning emails can only be sent to addresses on the same domain (`fluxvale.com`). This is why external emails fail.

2. **Missing `PHX_HOST`**: The `fluxvale-platform-secrets` Kubernetes secret and the deployment manifest do not include `PHX_HOST`. The `runtime.exs` falls back to `example.com`, which causes:
   - Magic links in emails to point to `https://example.com/auth/verify?token=...`
   - Health check requests to redirect to `https://example.com`
   - Any URL generation in the app to be incorrect

## Decisions
- **Add `PHX_HOST` as a plain env var via kustomize patches** rather than adding it to the Kubernetes secrets. `PHX_HOST` is not sensitive — it's just the public domain name.
- **Staging**: `PHX_HOST=staging.fluxvale.com` (matches the IngressRoute hostname)
- **Production**: `PHX_HOST=www.fluxvale.com` (matches the IngressRoute hostname)
- **Use JSON patches in kustomization.yaml overlays** to inject the env var into the platform deployment without modifying the shared base manifest.

## Related Issues
- [Postmark account approval](https://account.postmarkapp.com) — User needs to complete Postmark account verification to send to external addresses.

## Outcome
After this change and once Postmark approves the account, magic link emails will:
1. Be delivered to the correct recipient address
2. Contain links pointing to the real domain (`www.fluxvale.com` in production)

## References
- `infra/flux/staging/kustomization.yaml`
- `infra/flux/production/kustomization.yaml`
- `infra/flux/base/apps/platform-deployment.yaml`
- `apps/platform/config/runtime.exs`
- `apps/platform/lib/flux_vale/domains/identity/senders/magic_link_sender.ex`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-27
- **Merged via:** PR #111
- **Outcome:** Added `PHX_HOST` env var to both staging (`staging.fluxvale.com`) and production (`www.fluxvale.com`) platform deployments via kustomize JSON patches. This fixes broken magic link URLs and health check redirects. Postmark account approval still pending for external email delivery.
