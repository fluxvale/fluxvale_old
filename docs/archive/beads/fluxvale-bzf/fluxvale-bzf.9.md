# fluxvale-bzf.9 — Dodo Payments compliance: marketing landing + legal pages

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** —

## Goal

Make `fluxvale.com` compliant for Dodo Payments merchant application by adding footer navigation + three legal pages (Privacy, Terms, Refund) as public routes, and enhancing the public landing page with visible pricing (credit-based PAYG model), business identity, contact info, and social links.

## Context

Dodo Payments (Merchant of Record) requires — both at application time and ongoing — that the merchant's site clearly describes the product, shows visible pricing, and provides footer links to Privacy Policy, Terms of Service, and Refund Policy, plus reachable contact info. The current `HomePage` (`apps/web/src/pages/home.tsx`) has a hero + features but no pricing section, no legal nav, and a footer with only a logo + copyright.

Pricing is **credit-based pay-as-you-go** (not tiered plans) and is wired up in the backend (epic `fluxvale-bzf`, sub-tasks `.1`/`.2`/`.4` shipped):

- **1 credit = 1 USD cent** (integer USD cents everywhere; matches Stripe convention).
- **Welcome bonus**: 300 credits ($3.00) at signup (`config :flux_vale, :welcome_credit_amount, 300`).
- **Usage rates** (`config :flux_vale, :usage_rates, cpu: 60, ram: 3, storage: 1`) — credits per **unit-hour**:
  - CPU: 60 credits / core / hour → **$0.60 / core / hr**
  - RAM: 3 credits / GB / hour → **$0.03 / GB / hr**
  - Storage: 1 credit / GB / hour → **$0.01 / GB / hr**
  - Worked example: 1 CPU + 1 GB RAM + 1 GB storage ≈ **$0.64 / hr**.

Dodo Payments integration itself is the sibling task `fluxvale-bzf.3` (still open) — this issue (`.9`) is what unblocks the **merchant application approval**, regardless of when the engineering integration lands.

## Decisions

### Scope split — 2 sequenced PRs

- **PR 1 (`.9.1`):** Footer + 3 legal pages + routes + `PublicLayout` extraction. Ships a compliance-ready site that can be submitted to Dodo immediately after merge.
- **PR 2 (`.9.2`):** Landing page enhancement — pricing section using the credit model, business identity block, contact CTA, social links, trust signals.

Split rationale: PR 1 unblocks the application; PR 2 is iterative content polish. Each is small enough to review quickly. The natural seam (legal foundation vs. marketing enhancement) keeps PRs independently revertable.

### Account type & business identity

- **Individual account** at Dodo (founder's sole-proprietor trade name, not a registered entity). Rationale: simplest verification path; sole-prop income flows through personal taxes, so Dodo classifies it as Individual.
- **Business identity block** in footer shows founder name + country + contact email. Designed with a `BUSINESS_IDENTITY` constant at the top of `PublicLayout` so swapping to a Registered Entity later is a one-place edit (`// TODO(bzf.9): swap when incorporating`).

### Pricing presentation

- **Pricing as a section on `/`** (the existing `HomePage`), **not** a separate `/pricing` route. FluxVale has one simple PAYG model — a dedicated page would be overkill. Reconsider if/when tiered plans arrive.
- **Rates sourced from a single constant** (`PRICING`) inside `home.tsx` that mirrors `apps/platform/config/config.exs:90` — comment cross-references the source of truth so a future rate change doesn't drift between frontend and backend.

### Legal page content

- **Draft boilerplate templates**, clearly marked at the top of each page with a `Draft — needs lawyer review` banner. Templates are tuned for a SaaS PaaS that:
  - Processes account info (email, name) via Authentik OIDC
  - Stores customer-uploaded application code, environment variables, pod configurations, deployment logs
  - Charges via a Merchant of Record (Dodo Payments) — FluxVale never touches raw card data
  - Deploys customer code to self-hosted Kubernetes infrastructure
- **Subprocessors** (verified from `infra/secrets/fnox.toml` + grep):
  - **Authentik** (self-hosted on FluxVale infra) — OIDC authentication
  - **Postmark** (postmarkapp.com) — transactional email
  - **Cloudflare** — DNS, TLS termination
  - **Dodo Payments** (dodopayments.com) — payment processing as MoR (once `bzf.3` ships)
  - **Self-hosted infrastructure** — FluxVale operates its own servers (per the Logo tagline "Effortless self-hosting for modern teams"); no third-party cloud provider verified in `infra/`
- **No Cookie Policy page** — FluxVale uses only essential session cookies (no third-party tracking, no analytics yet). Noted in the Privacy Policy. Revisit if analytics get added.

### Routes & layout

- **Separate top-level routes**: `/privacy`, `/terms`, `/refund`. Compliance checkers and deep-linking both favor this over a `/legal/*` prefix.
- **`PublicLayout` shared component** at `apps/web/src/components/layout/PublicLayout.tsx`. Replaces the duplicated header/footer in `home.tsx`. The three legal pages reuse it. Header: Logo + "Sign in" CTA. Footer: Logo + copyright + legal nav + business identity + contact.
- **Legal pages share a `LegalPage` content shell** (max-w-3cl prose container + draft banner + last-updated stamp) to keep visual consistency without copy-paste.

### Domain & contact info

- **Production domain**: `https://fluxvale.com` in legal text. Note: `fluxvale.com` redirects to `www.fluxvale.com` via Cloudflare Page Rule (per `fluxvale-8bu`); both resolve, naked domain is what customers type.
- **Contact email**: `hello@fluxvale.com` (used in footer + Privacy Policy + Refund Policy).
- **Physical address**: city + country only on the public site. Dodo asks for full address on the *application form*, not the public site — and putting a home address on a public page is unnecessary for a sole-prop.

### Social links

- **GitHub repo link only**: `https://github.com/FluxVale/fluxvale` (per engineer decision). No founder/product socials yet.

## Scope (PR 1 — `.9.1`)

- `apps/web/src/components/layout/PublicLayout.tsx` — shared shell (header + footer + legal nav)
- `apps/web/src/components/layout/PublicLayout.test.tsx` — render + footer link assertions
- `apps/web/src/components/layout/LegalPage.tsx` — content shell for legal docs (draft banner + prose container)
- `apps/web/src/pages/privacy.tsx` + `privacy.test.tsx` — Privacy Policy
- `apps/web/src/pages/terms.tsx` + `terms.test.tsx` — Terms of Service
- `apps/web/src/pages/refund.tsx` + `refund.test.tsx` — Refund Policy
- `apps/web/src/pages/home.tsx` — refactor to use `PublicLayout` (no marketing content change)
- `apps/web/src/pages/home.test.tsx` — update assertions to match the new footer layout
- `apps/web/src/App.tsx` — add `/privacy`, `/terms`, `/refund` routes wrapped in `RouteErrorBoundary`

## Validation (PR 1 — `.9.1`)

- `npm run typecheck` clean ✓
- `npm run lint` clean (0 errors, 0 warnings on new files; pre-existing warnings unchanged) ✓
- `npm run format:check` clean ✓
- `npm run test:coverage` — **591 tests passing** (26 new tests across PublicLayout, LegalPage, privacy, terms, refund), web coverage 95.96% (delta +0.02% vs main, no regression) ✓
- `npm run build` succeeds ✓
- Quality-gate Rust script: `VERDICT: READY TO COMMIT` (patch check clean — no uncovered added lines) ✓
- Manual verification pending (run `npm run dev` and click through `/`, `/privacy`, `/terms`, `/refund`)

## Scope (PR 2 — `.9.2`, future)

- Pricing section on `HomePage` (credit model + worked example + welcome bonus callout)
- Contact CTA section (mailto + GitHub link)
- Trust signals (HTTPS, self-hosted, payment-partner badge placeholder)

Note: business identity block in `PublicLayout` footer (founder name, country, email) was shipped in PR 1 since the `BUSINESS_IDENTITY` constant already drives the footer copyright line.

## Validation (PR 2 — `.9.2`)

- `npm run typecheck` clean
- `npm run lint` clean (29 warnings, same as post-PR-1 baseline; no new warnings introduced)
- `npm run format:check` clean
- `npm run test:coverage` — **599 tests passing** (8 new tests covering pricing rates, welcome bonus, worked example, final CTA, contact email), web coverage 95.97% (delta +0.01% vs post-PR-1 main, no regression)
- `npm run build` succeeds
- Quality-gate Rust script: `VERDICT: READY TO COMMIT` (patch check clean — no uncovered added lines)
- Manual verification pending reviewer (visual check of pricing section + final CTA layout)

## References

- Parent epic: `fluxvale-bzf`
- Pricing source of truth: `apps/platform/config/config.exs:90` (`usage_rates`), `apps/platform/config/config.exs:87` (`welcome_credit_amount`)
- Dodo Payments verification docs: https://docs.dodopayments.com/miscellaneous/verification-process
- Card-network website compliance checklist (Peach Payments writeup, comparable to Dodo's expectations): https://support.peachpayments.com/support/solutions/articles/47001241285
- Existing `HomePage`: `apps/web/src/pages/home.tsx`
- Existing `Logo` (with `tagline` variant "Effortless self-hosting for modern teams"): `apps/web/src/components/ui/Logo.tsx`
- Existing public route test pattern: `apps/web/src/pages/home.test.tsx`
- Test utils: `apps/web/src/test/utils.tsx` (`createWrapper({ withRouter: true })`)
- Existing layout component (convention reference): `apps/web/src/components/layout/AuthenticatedLayout.tsx`

## Completion

- **Status:** Closed (PR 1 merged; PR 2 awaiting review)
- **Claimed at:** 2026-07-21
- **PR 1:** https://github.com/fluxvale/fluxvale/pull/309 — merged 2026-07-21 (squash, commit `5954659`)
- **PR 2:** https://github.com/fluxvale/fluxvale/pull/310
- **Merged via:** PR 1 merged via #309; PR 2 pending
- **Outcome (PR 1):** Added `PublicLayout` (shared header/footer for public pages) with `BUSINESS_IDENTITY` constant, `LegalPage` content shell, three draft legal pages (Privacy, Terms, Refund) with subprocessor disclosures + cross-links + draft banners, refactored `HomePage` to use the shared layout, wired `/privacy`, `/terms`, `/refund` routes. Site is now structurally compliant for Dodo Payments merchant review.
- **Outcome (PR 2):** Added pricing section to landing page showing the credit-based PAYG model (CPU $0.60/core·hr, RAM $0.03/GB·hr, Storage $0.01/GB·hr), welcome-bonus callout ($3 free credits at signup), worked-example showing $0.64/hr for a typical small app with stop-to-pay-only-storage framing, and a final "Ready to ship?" CTA section with Get started + Email us buttons plus inline contact + GitHub links. `PRICING` constant in `home.tsx` cross-references `apps/platform/config/config.exs:90` as the source of truth. Skipped: dedicated trust-signals section (Features already covers isolation/reliability), payment-partner badge (deferred to bzf.3 once Dodo integration ships).
