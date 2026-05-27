# beads Task: 5lp — Set up Postmark email sending for Phoenix

## Goal
Configure the existing Swoosh mailer to send transactional emails via Postmark in staging/production, using fnox (Bitwarden SM) for secret management.

## Context
Magic link authentication is already implemented and works in development (via Swoosh Local adapter at `/dev/mailbox`). To enable signups in staging and production, we need a real email provider. The user has a Postmark account and wants the API key managed through fnox, following the project's existing secret management pattern.

## Decisions

- **Adapter:** `Swoosh.Adapters.Postmark` — included with Swoosh, no extra dependency needed.
- **API client:** `Swoosh.ApiClient.Req` — already configured in `prod.exs`; the app already depends on `:req`.
- **Secret management:** `POSTMARK_API_KEY` added to `fnox.toml` for both staging and production profiles. The runtime config reads it via `FluxVale.Secrets.get/1`.
- **Sender address:** Configurable via `POSTMARK_SENDER_EMAIL` (defaults to `noreply@fluxvale.com` if unset). This lets the user verify a custom sender signature in Postmark.
- **Web URL for magic links:** Production `web_url` is derived from `PHX_HOST` so magic links point to the correct domain (`https://staging.fluxvale.com` / `https://www.fluxvale.com`).
- **Dev/test unchanged:** Local adapter in dev, Test adapter in test.

## References
- Swoosh Postmark adapter docs: https://hexdocs.pm/swoosh/Swoosh.Adapters.Postmark.html
- Parent issue: fluxvale-5lp
- Existing mailer: `apps/platform/lib/flux_vale/mailer.ex`
- Existing sender: `apps/platform/lib/flux_vale/domains/identity/senders/magic_link_sender.ex`
- Secret manager: `apps/platform/lib/flux_vale/secrets.ex`

## Validation

- `mix compile` passes
- `mix test` passes (300 tests, 0 failures)
- `mix lint.ci` passes (format + credo clean)
- `mix dialyzer` passes (0 errors)
- Coverage: 86.1% (baseline: 85.8%, delta: +0.3%)
- Manual verification: In dev, `/dev/mailbox` still works. In production, `FluxVale.Secrets.get("POSTMARK_API_KEY")` resolves correctly via fnox/Bitwarden SM.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-26
- **Closed at:** 2026-05-27
- **Merged via:** PR #107
- **Outcome:** Configured Postmark adapter in production runtime config, wired sender email and web URL from fnox secrets, updated MagicLinkSender to use configurable sender address.
