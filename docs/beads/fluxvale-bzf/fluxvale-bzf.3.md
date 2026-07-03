# fluxvale-bzf.3 — Dodo Payments integration: buy-credits checkout + webhook + secrets

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1`

## Goal
Integrate Dodo Payments (Merchant of Record) via a Req-based client: a buy-credits checkout flow and a webhook that posts credits to the wallet on confirmed payment.

## Decisions
- No SDK — call Dodo REST via `Req` (project-mandated HTTP client).
- Secrets via `FluxVale.Secrets`/fnox (`DODO_API_KEY`, `DODO_WEBHOOK_SECRET`).
- Webhook route in the unauthenticated scope (`router.ex:56` area).
- Idempotent credit posting keyed by Dodo payment id.

## Scope
- `FluxVale.Billing.Dodo` Req client (create checkout, retrieve payment).
- Buy-credits action/controller → returns Dodo checkout URL.
- Webhook controller + route (signature/secret verification); idempotent credit posting on success.
- Secrets config (`runtime.exs` + fnox prod entry); sandbox testing.

## Validation
- Sandbox buy → webhook → balance increases; replayed webhook → no double-credit.

## References
- Foundation `bzf.1`; `lib/flux_vale/secrets.ex`; `infra/secrets/fnox.toml`; `flux_vale_web/router.ex`.

## Completion
- [ ] _to be filled on completion_
