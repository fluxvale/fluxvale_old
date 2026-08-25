# fluxvale-bzf.7 — Billing frontend: balance, buy-credits, invoices, nav

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1`, `fluxvale-bzf.3`

## Goal
Build the user-facing billing UI: wallet balance/credits display, buy-credits flow, invoice list/detail, and sidebar navigation entry.

## Context
Reusable primitives exist but are unwired: `UsageMeter`, `PlanCard`, `StatCard`. Build pages/routes/api-hooks/types on top of them.

## Scope
- `/billing` route + pages: balance card (`StatCard`/`UsageMeter`), buy-credits modal (calls Dodo checkout from `bzf.3`), invoices table + detail.
- API client hooks + types for wallet/credits/invoices.
- Sidebar nav entry (currently only in Storybook demo copy).

## Validation
- User sees live balance; can buy credits; can view invoices.

## References
- Data `bzf.1`, buy flow `bzf.3`; `apps/web/src/components/ui/{UsageMeter,PlanCard,StatCard}.tsx`.

## Completion
- [ ] _to be filled on completion_
