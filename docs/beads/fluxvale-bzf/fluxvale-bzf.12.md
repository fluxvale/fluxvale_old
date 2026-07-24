# beads Task: bzf.12 — DMCA policy + Acceptable Use Policy + de-Dodo legal pages

## Goal
Add DMCA copyright takedown policy and Acceptable Use Policy as new legal pages, remove Dodo Payments / Merchant of Record references from the existing three legal pages (Terms, Privacy, Refund), and wire all five pages into the footer.

## Context
The existing legal pages (bzf.9, PR #310) were written for the Dodo Payments merchant application. Dodo rejected FluxVale under their "hosting, servers, and infrastructure" prohibited category. FluxVale is switching to a direct payment gateway (PayMongo), which means:
- No Merchant of Record — FluxVale is the seller
- DMCA safe harbor protection is needed (activates by publishing a takedown procedure)
- An Acceptable Use Policy is needed (what users can/can't do, enforcement)

These are standard for every hosting provider (Pikapods, RepoCloud, etc.).

## Decisions
- **Provider-neutral language** — use "our payment processor" instead of naming PayMongo/Dodo, so pages survive any future provider switch
- **Boilerplate with lawyer-review markers** — same approach as bzf.9, using the existing `LegalPage` component's draft banner
- **DMCA agent email** — use `copyright@fluxvale.com` for DMCA notices, `abuse@fluxvale.com` for AUP violations (both forward to the same inbox for now; can be separated later)
- **Existing `BUSINESS_IDENTITY`** — add `copyrightEmail` and `abuseEmail` fields, defaulting to the existing `contactEmail` value

## Scope

### New pages (2 files + 2 tests)
1. `apps/web/src/pages/dmca.tsx` — DMCA Policy at `/dmca`
2. `apps/web/src/pages/acceptable_use.tsx` — Acceptable Use Policy at `/acceptable-use`

### De-Dodo'd pages (3 existing files + test updates)
3. `apps/web/src/pages/terms.tsx` — replace Dodo/MoR refs with provider-neutral language; add cross-links to DMCA + AUP
4. `apps/web/src/pages/privacy.tsx` — replace Dodo subprocessor with generic "payment processor"
5. `apps/web/src/pages/refund.tsx` — replace Dodo refund processing language

### Navigation (3 existing files)
6. `apps/web/src/App.tsx` — add `/dmca` and `/acceptable-use` routes
7. `apps/web/src/components/layout/PublicLayout.tsx` — add DMCA + AUP links to footer
8. `apps/web/src/components/layout/business-identity.ts` — add `copyrightEmail` + `abuseEmail`

### Tests (update existing + add new)
9. Update `terms.test.tsx`, `privacy.test.tsx`, `refund.test.tsx` — remove Dodo-specific assertions
10. Update `PublicLayout.test.tsx` — assert new footer links
11. New `dmca.test.tsx` and `acceptable_use.test.tsx`

## Validation
- ✅ `npm run typecheck` — clean
- ✅ `npm run lint` — 0 errors (29 pre-existing warnings)
- ✅ `npm run format:check` — clean
- ✅ `npm run test:run` — 621 tests pass
- ✅ `npm run build` — succeeds
- ✅ `npm run test:coverage` — 95.98% (weighted)
- ✅ Patch coverage: 0 uncovered added lines
- ✅ Zero "Dodo Payments" or "Merchant of Record" references remaining in `apps/web/src/`

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-23
- **Closed at:** 2026-07-23
- **Merged via:** PR #317
- **Outcome:** Added DMCA Policy (/dmca) and Acceptable Use Policy (/acceptable-use) as new legal pages with full takedown procedure, counter-notice, repeat-infringer, prohibited content/activities, and enforcement sections. De-Dodo'd all three existing legal pages (Terms, Privacy, Refund) — replaced 15+ Dodo Payments / Merchant of Record references with provider-neutral "payment processor" language. Added copyright@fluxvale.com and abuse@fluxvale.com to business-identity. Wired all 5 legal pages into the footer.
