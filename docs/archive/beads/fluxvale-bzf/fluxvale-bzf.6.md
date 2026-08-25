# fluxvale-bzf.6 — Invoices & billing history + email receipt

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.3`, `fluxvale-bzf.4`

## Goal
Generate invoices with line items (credits purchased, usage consumed) per billing period and email a receipt via the existing mailer.

## Context
Swoosh mailer already wired (Postmark in prod). Depends on purchases (`bzf.3`) and usage (`bzf.4`).

## Scope
- `Invoice` / `LineItem` resources.
- Billing-period concept + closeout job generating invoices (summarize purchases + usage deductions).
- Receipt email on purchase and period closeout (HTML/PDF render).
- Tests.

## Validation
- A purchase and a period of usage produce a correct invoice; receipt email sent.

## References
- Purchases `bzf.3`, usage `bzf.4`; `FluxVale.Mailer` (Swoosh/Postmark).

## Completion
- [ ] _to be filled on completion_
