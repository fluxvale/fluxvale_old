# fluxvale-2te — Make pod subdomain URL clickable + hide until pod is running

**Priority:** P2 · **Type:** UX polish · **Ships in:** PR #316 (with `fluxvale-bbt` + `fluxvale-kyd`)

## Goal

Make the pod subdomain URL a clickable external link, and only render it as a
link once the pod is `:running`. Bundled with PR #316 because it's downstream
of the cert + APP_DOMAIN fixes (a clickable link to an HSTS-blocked or wrong-
domain URL is worse than plain text).

## Context

Surfaced during the `fluxvale-ozu.6` staging E2E (2026-07-22) after PR #316's
infra fixes were validated. The URL is currently rendered as plain text at:
- `apps/web/src/features/pods/components/PodCard.tsx:26-30` — shown whenever
  `pod.subdomain` exists, regardless of status.
- `apps/web/src/pages/pods/[id].tsx:210-215` — same pattern in a
  `DescriptionList` row.

A clickable link to a pod that isn't `:running` yet would 502 (deploying) or
serve stale content (stopped/error). Hide the link until ready; show a
placeholder so the layout doesn't reflow on state transitions.

## Decisions

- **Placeholder when not running: option 2 — show "Not ready" text** (not hide
  the row entirely). Keeps the Subdomain row present in the DescriptionList so
  the card layout is stable across `:pending → :deploying → :starting → :running`
  transitions. Same pattern in PodCard: keep the line present, swap content.
- **External link semantics:** `<a href target="_blank" rel="noopener noreferrer">`.
  `noopener` prevents the new tab from accessing `window.opener` (phishing
  vector); `noreferrer` is belt-and-suspenders. Both are standard for
  user-content external links.
- **Gate on `pod.status === "running"` only** — not on a transitional subset.
  A `:stopped` or `:error` pod's subdomain may still serve stale content briefly
  (K8s termination grace) but linking there is misleading; treat the same as
  not-running.
- **Skip `DomainCard.tsx`** — that component manages custom domains (CNAME
  target display + add-domain flow), not the primary subdomain. The URL there
  is presented as a value to copy, not as a "click to visit" affordance.
- **Bundled into PR #316** rather than a separate PR. All three changes
  (`bbt`/`kyd`/`2te`) close out the "staging browser access" theme that
  surfaced during ozu.6; the UX change is downstream of the infra fixes
  (clickable link to a broken URL is worse than plain text). One PR keeps
  the staging fix + visible polish atomic.
- **Test additions** in `PodCard.test.tsx` and `[id].test.tsx`:
  - "renders clickable link to subdomain URL when status is running"
  - "renders Not ready placeholder when status is not running"
  - "does not render subdomain line at all when subdomain is absent"

## Scope Boundaries

**In scope:** `PodCard.tsx`, `[id].tsx` Subdomain row, plus tests.
**Out of scope:** redesigning the pod detail layout (separate epic
`fluxvale-oge`); changing `DomainCard.tsx`; adding a "copy URL" affordance
(separate `CopyField` component exists for that).

## References

- Surfaced in: `fluxvale-ozu.6` staging E2E (after PR #316 live-apply)
- Files:
  - `apps/web/src/features/pods/components/PodCard.tsx:26-30`
  - `apps/web/src/pages/pods/[id].tsx:210-215`
- Pod status enum source of truth: `apps/web/src/api/pod-types.ts`
- Existing tests:
  - `apps/web/src/features/pods/components/PodCard.test.tsx`
  - `apps/web/src/pages/pods/[id].test.tsx`
- Ships with: `fluxvale-bbt` + `fluxvale-kyd` in PR #316

## Validation

- `npm run lint`, `npm run format:check`, `npm run typecheck`, `npm run test:run` all green.
- Manual: pod detail page shows "Not ready" while `:starting`, switches to
  clickable `https://<slug>.staging.fluxvale.app` link on `:running`. List
  card behaves the same.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-22
- **Merged via:** PR #316 — https://github.com/fluxvale/fluxvale/pull/316
- **Outcome:** PodCard.tsx and [id].tsx render the subdomain as an external `<a target="_blank" rel="noopener noreferrer">` link when `pod.status === "running"`, and show a "Not ready" placeholder otherwise (keeps the row present across transitions so the layout doesn't reflow). Tests cover running-link, not-running-placeholder, and absent-subdomain cases.
