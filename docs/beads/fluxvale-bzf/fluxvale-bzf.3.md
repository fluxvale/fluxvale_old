# beads Task: bzf.3 — Dodo Payments integration

## Goal
Integrate Dodo Payments as the Merchant of Record for FluxVale: a buy-credits checkout flow (backend creates a Dodo Checkout Session, frontend redirects) and a webhook that idempotently posts credits to the user's wallet on `payment.succeeded`.

## Context
Part of the **Phase 1.5: Billing & Payments** epic (`fluxvale-bzf`). Depends on `bzf.1` (Billing foundation — merged) and `bzf.11` (RepoCloud-parity rates — merged). This is the critical-path item that unblocks `bzf.6` (invoices), `bzf.7` (billing frontend), and `bzf.8` (E2E closeout).

Dodo account is set up (individual KYC, FluxVale brand created in both test and live modes). All implementation will be testable against Dodo's **test mode** API (`https://test.dodopayments.com`); live mode is a config flip at go-live time.

## Decisions

### Dodo integration shape
- **Checkout Sessions** (recommended path per Dodo docs): backend creates a session via `POST /checkouts`, returns `checkout_url`, frontend redirects. Hosted checkout on Dodo's domain — no PCI scope, no embedded form.
- **Webhook via Standard Webhooks spec** (HMAC-SHA256). Three headers: `webhook-id`, `webhook-signature`, `webhook-timestamp`. Verify using `DODO_WEBHOOK_KEY`.
- **API endpoints**: `https://test.dodopayments.com` (test) / `https://api.dodopayments.com` (live), configurable via `DODO_API_BASE_URL` env var.

### Credit packages (PROPOSED DEFAULT — user can override)
**Fixed tiers**: $5 / $10 / $25 / $50 (4 products created manually in Dodo dashboard). Reasons:
- Common pattern (PikaPods, most SaaS use fixed tiers)
- Cleaner UX (4 buttons vs custom amount input)
- Per-tier revenue analytics in Dodo dashboard
- Easy to add/remove tiers later (one config entry + one Dodo product)

Each tier maps to a Dodo `product_id` stored in config: `config :flux_vale, :dodo_credit_packages, %{500 => "prod_xxx", 1000 => "prod_yyy", 2500 => "prod_zzz", 5000 => "prod_www"}`.

User must create these 4 products manually in Dodo dashboard before testing end-to-end. Names: "FluxVale Credits - $5", etc. Type: one-time payment. Price: $5/$10/$25/$50 USD.

### User→wallet binding via checkout metadata
The buy-credits controller passes `metadata: %{"fluxvale_user_id" => user.id, "fluxvale_credits" => credits}` when creating the Dodo Checkout Session. The webhook reads `data.metadata` to know who to credit and how much. This avoids needing to look up the user by email (fragile — what if they used a different email at checkout?).

### Idempotency
Use Dodo's `payment_id` (from `data.payment_id` in webhook payload) as the `idempotency_key` when calling `Billing.post/5`. The existing `(wallet_id, idempotency_key)` unique constraint at the DB level handles replayed webhooks automatically — same `payment_id` for the same wallet returns the original transaction, no double-credit.

### Reason atom
Use existing `:purchase` from `CreditTransaction.Reason` (already in the enum, moduledoc explicitly references bzf.3).

### Single-brand defensive check
Per the multi-brand routing discussion (2026-07-21): webhook handler reads `data.brand_id` and **warns** (via Logger) if it doesn't match the configured FluxVale brand ID, but **still processes** the webhook. This catches accidental misconfigurations early without blocking legitimate traffic. When Product2 ships, a Dodo Transformation will route webhooks by brand_id before they hit FluxVale's endpoint.

### Webhook signature verification — manual, no library
Implement Standard Webhooks HMAC-SHA256 verification directly using Erlang's `:crypto` (~20 lines). The spec is well-documented and stable. Adding a Hex dependency for this trivial crypto operation is overkill. Manual implementation also keeps the verification logic visible/auditable in the codebase.

### Sync processing, immediate 200
Dodo retries on non-2xx with exponential backoff (up to 8 attempts over ~28 hours). The credit-posting work is tiny (one `Billing.post/5` call against the local DB). Process synchronously inside the webhook handler and return 200 on success, 200 on duplicate (idempotent no-op), 500 on unexpected error (triggers Dodo retry). No Oban background job needed for v1.

### Frontend scope: backend-only for bzf.3
The frontend (buy-credits button, balance display, redirect handling) is `bzf.7`. This PR delivers the backend API surface (`POST /api/billing/buy-credits` and `POST /api/billing/dodo-webhook`) and is testable via Bruno/curl against the test mode API. `bzf.7` consumes the API.

### Webhook URL path
`/api/billing/dodo-webhook` (unauthenticated scope — Dodo calls it from outside). Buy-credits endpoint at `/api/billing/buy-credits` (authenticated scope — current user).

## Scope

### New files
1. `apps/platform/lib/flux_vale/billing/dodo.ex` — Req-based Dodo API client (`create_checkout/2`, `get_payment/1`)
2. `apps/platform/lib/flux_vale/billing/dodo/webhook.ex` — Standard Webhooks signature verification (pure functions: `verify/3`, `parse_payload/1`)
3. `apps/platform/lib/flux_vale_web/controllers/billing_controller.ex` — `buy_credits/2` action
4. `apps/platform/lib/flux_vale_web/controllers/dodo_webhook_controller.ex` — `webhook/2` action
5. Tests for all four above

### Modified files
1. `apps/platform/lib/flux_vale_web/router.ex` — add `/api/billing/buy-credits` (authenticated) and `/api/billing/dodo-webhook` (unauthenticated) routes
2. `apps/platform/config/runtime.exs` — load `DODO_API_KEY`, `DODO_WEBHOOK_KEY`, `DODO_API_BASE_URL` from `FluxVale.Secrets`
3. `apps/platform/config/config.exs` — add `dodo_credit_packages` map (credit amount → product_id), `dodo_brand_id`, default `dodo_api_base_url`
4. `infra/secrets/fnox.toml` — add `DODO_API_KEY`, `DODO_WEBHOOK_KEY` entries for staging and production profiles

### Out of scope (handled in other tasks)
- Frontend buy-credits UI (`bzf.7`)
- Invoices/receipts (`bzf.6`)
- Refund handling (separate webhook event type — future task)
- Subscription billing (FluxVale is prepaid credits only for MVP)
- Multi-brand webhook routing (Dodo Transformations — when Product2 ships)

## Validation
- ✅ `mix test test/flux_vale/billing/dodo/` — 21 tests pass (webhook verifier + Dodo client)
- ✅ `mix test test/flux_vale_web/controllers/billing_controller_test.exs` — 8 tests pass (buy-credits endpoint)
- ✅ `mix test test/flux_vale_web/controllers/dodo_webhook_controller_test.exs` — 6 tests pass (webhook controller: valid payment, idempotency, invalid signature, unknown event, missing metadata, ghost user)
- ✅ `mix test` (full suite) — 672 tests, 0 failures, no regressions in bzf.1/bzf.2/bzf.4/bzf.11
- ✅ `mix compile --warnings-as-errors` — clean
- ✅ `mix lint.ci` — 0 issues (formatter + credo)
- ✅ `mix dialyzer` — 0 errors (initial run flagged a spec mismatch on `verify/3`; fixed the spec to be honest about the `{:missing_header, name}` return shape)
- ✅ `MIX_ENV=test mix coveralls.json` — 95.06% coverage
- ✅ Patch coverage: 0 uncovered added lines
- ✅ No OpenAPI types regeneration needed (no public Ash attribute changes; only a `defdelegate` added to Accounts)
- Manual end-to-end sandbox test: pending (requires user to create the 4 credit-package products in Dodo dashboard and configure product IDs + webhook URL)

## Implementation notes (added during implementation)

### Accounts.Operations module created
The webhook controller needs to look up a user's personal org by `user_id` (string), but `Accounts` only had `provision_personal_org/1` (takes a User struct). Per AGENTS.md, new Accounts operations must live in a sibling `FluxVale.Accounts.Operations` module rather than extending the legacy inline `def` pattern. Created `lib/flux_vale/domains/accounts/operations.ex` with `personal_org_for_user/1`, exposed via `defdelegate` on `FluxVale.Accounts`. This is the first Operations module for the Accounts domain (`fluxvale-3th` tracks the broader refactor of the legacy `provision_personal_org/1` to the same pattern).

### RawBody plug for webhook signature verification
Phoenix's `Plug.Parsers` consumes the request body when parsing JSON, leaving no way for the webhook controller to access the exact bytes Dodo sent (which is required for HMAC verification). Added `FluxValeWeb.Plugs.RawBody` as a `body_reader` for `Plug.Parsers` in `endpoint.ex` — it stores the raw body in `conn.assigns.raw_body` as a side-effect of normal parsing. Cost is negligible (only invoked for parsed POST bodies, just keeps a reference to the same buffer Plug.Parsers already holds).

### Test infrastructure: Mimic.copy additions
Added `Mimic.copy(FluxVale.Secrets)` and `Mimic.copy(FluxVale.Billing.Dodo)` to `test/test_helper.exs` so tests can stub the secrets module (for the webhook secret) and the Dodo client (for the buy-credits controller).

### Phoenix.ConnTest bypasses Plug.Parsers
Tests using `Phoenix.ConnTest.post/3` bypass the endpoint pipeline (and therefore the RawBody plug). The webhook controller test manually sets `conn.assigns.raw_body` to the same JSON-encoded bytes it signs over. This is documented in the test helper.

### Styler ↔ Credo conflict on pipe chains
Styler wants leading-subject pipes (`:second |> System.system_time() |> Integer.to_string()`) but Credo's `OnePipePerLine` rule wants each pipe on its own line. Multi-line leading-subject pipes satisfy both:
```elixir
:second
|> System.system_time()
|> Integer.to_string()
```
Used this pattern via a `now_timestamp/0` helper in tests.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-21
- **Closed at:** 2026-07-21
- **Merged via:** PR #313
- **Outcome:** Delivered the Dodo Payments backend integration: buy-credits checkout (`POST /api/billing/buy-credits` creates a hosted Checkout Session with user-binding metadata) and idempotent webhook (`POST /api/billing/dodo-webhook` verifies Standard Webhooks HMAC signature, posts credits on `payment.succeeded` keyed by Dodo payment_id). Includes the first Accounts.Operations module (personal_org_for_user/1), a RawBody plug for signature verification, 35 new tests (95.06% coverage), and fnox.toml entries for prod secrets. Frontend (buy-credits UI) is bzf.7; manual sandbox E2E pending product creation in Dodo dashboard.
