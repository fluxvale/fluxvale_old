# fluxvale-a3l — Reposition landing page from dev-PaaS to catalog-PaaS

**Type:** task · **Priority:** P1 · **Parent:** — · **Depends on:** —

## Goal

Rewrite the marketing landing page (`apps/web/src/pages/home.tsx`) so it reads like Pikapods/RepoCloud (1-click catalog of open-source apps for self-hosters) instead of Fly.io/Vercel (dev-PaaS where you push code). Also fixes a pricing bug: PR #310 shipped the old placeholder rates, PR #312 (`bzf.11`) superseded them with RepoCloud-parity rates ~1 hour later — landing page is currently ~600x too expensive.

## Context

The actual product is a 1-click PaaS for self-hosted open-source apps (confirmed by `bzf.11` — "RepoCloud-parity rates" — and `fluxvale-0t1` — "MVP App Catalog"). The Logo tagline already nailed it ("Effortless self-hosting for modern teams"); only the HomePage drifted.

Real pricing (live on `main` after PR #312): `usage_rates: [cpu: "0.1", ram: "0.1", storage: "0.01"]` credits per unit-hour (1 credit = 1 USD cent) → **$0.001/core·hr, $0.001/GB·hr, $0.0001/GB·hr**. A typical 1 vCPU / 1 GB / 20 GB app running 24/7 ≈ **$2.88/month** (RepoCloud charges $3 — parity confirmed in `bzf.11`).

## Decisions

### Positioning pivot

- **From:** "Ship your apps. Skip the infrastructure." (dev-PaaS, Fly.io-style)
- **To:** "Self-host your favorite apps. Without running a server." (catalog-PaaS, Pikapods/RepoCloud-style)
- Hero, features, pricing, and final CTA all rewritten to match.

### Catalog references

- **Generic examples only** ("media servers, note-taking apps, password managers, and more") — per engineer decision. Don't name apps that aren't seeded yet (Kavita is the only one live; SilverBullet/PocketID/Actual Budget are in flight). Naming them would mislead.

### Pricing presentation

- **Bundle cards (primary)** — three sizes (Small/Medium/Large) with $/month for 24/7 operation + per-hour cost. Matches how RepoCloud/Pikapods present.
- **Per-resource rate details (secondary)** — small line below bundles showing the raw $/core·hr, $/GB·hr, $/storage-hr for techies. Both requested by engineer.
- Bundle math (computed from new rates):
  - **Starter** (1 vCPU · 1 GB RAM · 20 GB) → **$2.88/month** · ~$0.004/hour
  - **Standard** (2 vCPU · 2 GB RAM · 30 GB) → **$5.04/month** · ~$0.007/hour
  - **Power** (2 vCPU · 4 GB RAM · 50 GB) → **$7.92/month** · ~$0.011/hour
- Per-resource rate details line: "$0.001 / CPU core · hour · $0.001 / GB RAM · hour · $0.0001 / GB storage · hour"

### Funnel

- **Keep "Get started" CTA only** (no Browse-catalog link). `CatalogPage` calls `useRequireAuth` today, so unauthenticated visitors bouncing to `/catalog` would just hit the auth flow anyway. Cleaner to send them to signup directly. Per engineer decision.

### What stays

- `PublicLayout`, footer, legal nav, business identity, contact email (all from PR #309)
- Welcome bonus callout ($3 free credits — still accurate; now equals ~1 month of Starter)
- `PRICING` constant pattern with source-of-truth comment cross-referencing `config.exs`
- Final CTA structure (Get started + Email us buttons)

### Bug fix scope

The pricing bug is fixed as part of this rewrite (not a separate PR) because the rates are baked into the same `PRICING` constant I'm replacing. Splitting would mean either: (a) writing the old wrong rates first and fixing in a follow-up, or (b) shipping the repositioning without pricing and adding it later. Both are worse than fixing it here.

### Post-engineer-feedback revisions (2026-07-21)

Two corrections from the engineer before coding started:

1. **No idle / stop-with-storage claims.** FluxVale doesn't auto-stop idle apps, and the current metering code (`compute_hours/3` in `operations.ex`) actually stops billing storage too when a Pod is stopped (it shares the same `running_since` anchor as CPU/RAM). The Features card and pricing copy must NOT imply "stop and save" behavior. Filed as `fluxvale-06h` (P1) — when it ships, the landing page can be updated to advertise stop-with-storage-only billing.
2. **Pricing presentation: per-hour primary, $/month for 24/7 as secondary.** No bundle cards. Per engineer direction: "just show the individual price for each resource and display how much it would cost over a month." Matches Pikapods/RepoCloud convention.

Final rate-card layout: big number is `$X / unit · hour`, smaller line below is `≈ $Y / unit · month running 24/7`. Monthly figures assume a 730-hour month. Worked example: 1 vCPU + 1 GB RAM + 20 GB storage running 24/7 ≈ **$2.92/month**.

Metering is tracked **per second** internally (`DateTime.diff(..., :second)` in `compute_hours/3`), settled every 15 minutes via AshOban. Landing page can honestly say "per-second metering" or "billed hourly" — both are accurate (resolution is per-second, presentation is per-hour).

## Scope

- `apps/web/src/pages/home.tsx` — full rewrite of FEATURES + PRICING constants + hero/features/pricing/final-CTA JSX
- `apps/web/src/pages/home.test.tsx` — update assertions to match new copy + pricing structure

## Validation

- `npm run typecheck` / `lint` / `format:check` / `test:coverage` / `build` clean
- Quality-gate Rust script: READY TO COMMIT
- Automated review (`review-typescript-react-vite`): `CODE_REVIEW_APPROVED` or fixes applied
- Manual: visual click-through of `/` to confirm new copy + pricing layout

## References

- RepoCloud parity analysis: `fluxvale-bzf.11` task doc + PR #312
- Catalog epic: `fluxvale-0t1` (Kavita seeded; SilverBullet + PocketID in flight)
- Pricing source of truth: `apps/platform/config/config.exs:90` (`usage_rates`), `apps/platform/config/config.exs:87` (`welcome_credit_amount`)
- Logo tagline ("Effortless self-hosting for modern teams"): `apps/web/src/components/ui/Logo.tsx`
- Existing landing page (to be rewritten): `apps/web/src/pages/home.tsx`

## Completion

- **Status:** Closed (awaiting engineer review)
- **Claimed at:** 2026-07-21
- **PR:** https://github.com/fluxvale/fluxvale/pull/315
- **Merged via:** _—_
- **Outcome:** Rewrote landing page hero/features/pricing/final-CTA from dev-PaaS positioning (Fly.io/Vercel — "ship your apps", "container-native") to catalog-PaaS positioning (Pikapods/RepoCloud — "self-host your favorite apps", "1-click installs", "zero ops"). Replaced stale placeholder rates ($0.60/core·hr) with RepoCloud-parity rates ($0.001/core·hr) from PR #312 — fixes a 600x pricing bug introduced by PR #310. Per-resource rate cards (per-hour primary, per-month secondary) replace the old tier bundle concept. Filed `fluxvale-06h` for the deferred stop-with-storage-only billing feature.
