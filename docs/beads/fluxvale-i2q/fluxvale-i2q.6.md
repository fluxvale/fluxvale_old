# beads Task: i2q.6 — Domain Management UI

## Goal

Add a domain-management UI to the pod detail page: a prominent copyable primary
subdomain, an add/verify/remove custom-domain flow, and TLS status indicators —
built entirely on the existing `components/ui/` library, with a new
`features/domains/` feature folder following the `features/pods/` convention.

## Context

This is the final child (6/6) of the **i2q** epic (Phase 1.5: Networking & DNS).
The backend domain API (`fluxvale-i2q.5`, merged in PR #258) is live and the
OpenAPI-derived domain schemas are **already present in `apps/web/src/api/types.ts`**
(no regeneration needed). What's missing is the frontend: no `api.domains`
namespace, no domain hooks, no `features/domains/` components, and no surface on
the pod detail page.

The backend `Domain` resource (`apps/platform/lib/flux_vale/domains/infrastructure/resources/domain.ex`)
exposes: `name`, `status` (`pending | verified | active | error`),
`status_message`, `certificate_secret_name`, `pod_id`, `user_id`. JSON:API routes
(mounted under `/json`): `GET /json/domains` (filterable by `pod_id`),
`POST /json/domains`, `DELETE /json/domains/:id`, `PATCH /json/domains/:id/verify`.
MVP limit: **one custom domain per pod** (`unique_domain_per_pod` identity).

## Decisions

### Scope: single PR (frontend-only, one feature branch)

This task touches only `apps/web` and is one cohesive deliverable. Engineer
initially chose two sequenced PRs but then decided to **combine both into one
PR** (#268). All work ships from the single worktree/branch
`i2q.6-domain-management-ui`:

- **Data layer**: `api/domain-types.ts`, `api/client.ts` (`api.domains`),
  `api/hooks.ts` (`queryKeys.domains` + the 4 hooks). *(committed)*
- **UI + library primitive + page integration**: the new
  `components/ui/CopyButton.tsx` primitive (+ refactor `CopyField`), the
  `features/domains/` components, and wiring into `pages/pods/[id].tsx`.

### Placement — new "Domains" Card in the pod detail page main column

A new `<Card>` rendered after the Environment Variables card in the main column
of `pages/pods/[id].tsx` (after the current line ~242, inside `lg:col-span-2`).
Rationale: domains are first-class pod config (like Configuration + Env Vars),
the main column has room for the interactive add/verify/delete surface, and it
sits visually adjacent to the existing `Subdomain` row in the Configuration card.

### Primary subdomain — promote to a copyable `CopyField`

Render the built-in URL as a `CopyField` at the top of the Domains card showing
`https://<subdomain>.<APP_DOMAIN>` (reusing `config.domain`). Keep the existing
"Subdomain" term in the Configuration `DescriptionList` row (unchanged) so the
breadcrumb-style detail still reads naturally.

### API data layer (mirror `api.pods`)

- New `apps/web/src/api/domain-types.ts`: `DomainAttributes`, `DomainStatus`
  (`"pending" | "verified" | "active" | "error"`), `DomainWithPod`,
  `CreateDomainPayload` — mirroring `pod-types.ts`.
- Extend `api/client.ts` with an `api.domains` namespace: `list(podId?)`
  (`GET /json/domains?filter[pod_id]=`), `create({ name, pod_id })`, `delete(id)`,
  `verify(id)` (`PATCH /json/domains/:id/verify`). JSON:API headers/body per the
  pods precedent.
- Extend `api/hooks.ts`: `queryKeys.domains = { all, forPod(id), detail(id) }`,
  plus `useDomains(podId)`, `useCreateDomain`, `useVerifyDomain`,
  `useDeleteDomain`. Invalidation mirrors `useDeletePod`/`useCreatePod`.

### Feature folder — `features/domains/` (mirror `features/pods/`)

```
features/domains/
├── index.ts                     # barrel: components + hooks + types
├── hooks.ts                     # re-export from @/api/hooks
└── components/
    ├── DomainStatusBadge.tsx    # status enum -> Badge variant (copy PodStatusBadge)
    ├── DomainCard.tsx           # orchestrator: subdomain CopyField + domain rows + add CTA
    ├── AddDomainDialog.tsx      # Dialog + react-hook-form + zod + Input/Field/Button
    ├── DomainRow.tsx            # one domain: name + DomainStatusBadge + Verify/Remove
    └── *.test.tsx
```

### Components — reuse the library; one new primitive

| Need | Component | Status |
|------|-----------|--------|
| Subdomain URL copy | `CopyField` | exists |
| CNAME target copy (in add flow) | `CopyField` | exists |
| Add-domain modal | `Dialog` (Radix) | exists |
| Domain name input + validation | `Input` / `Field` + react-hook-form + zod | exists |
| Primary / danger buttons | `Button` variants | exists |
| TLS status pill | `Badge` (via `DomainStatusBadge`) | exists |
| Remove confirm | `ConfirmDialog` (`confirmVariant="danger"`) | exists |
| No-domain-yet state | `EmptyState` with add action | exists |
| Error messaging | `Alert variant="warning"/"danger"` + `status_message` | exists |
| **Icon-only inline copy** | — | **GAP → add `components/ui/CopyButton.tsx`** |

The only real gap is an **icon-only `CopyButton`** primitive (the existing
`CopyField` is a full labeled field — too heavy for an inline table-cell copy
affordance). I'll extract a small `CopyButton` (lucide `Copy`/`Check` +
`navigator.clipboard`, with the 1.5s "Copied" confirmation already in
`CopyField`), give it a `.test.tsx` + `.stories.tsx` to match the library
convention, and refactor `CopyField` to use it. This is the "add to the
component library" the engineer asked for.

### Add-domain flow

1. "Add Custom Domain" (`Button`, primary) → opens `AddDomainDialog`.
2. `Input` for domain name (zod: matches backend regex
   `^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$`, max 253).
3. Live CNAME instructions via `CopyField`: "Point
   `myapp.example.com` → `<subdomain>.<APP_DOMAIN>`" (copyable target).
4. Submit → `useCreateDomain` (`POST`) → domain created as `pending`.
5. Row shows `pending` + a "Verify DNS" `Button` → `useVerifyDomain`
   (`PATCH /:id/verify`).
6. Status moves `pending → verified → active` (active set by backend reconciler).
   `status_message` surfaced in an `Alert` on `error` (e.g. DNS mismatch, cert
   failure, Let's Encrypt rate limit).

### Verify polling

`useDomains(podId)` polls via `refetchInterval` (2s) while any domain is in a
non-terminal state (`pending`/`verified`), stopping once all reach
`active`/`error` — mirroring the existing pod-status polling in `usePod`.

### Gating

The Domains card renders only when `pod.status === "running"` (custom domains are
served once the pod is live; backend `deploy_custom_domains` only acts on running
pods). The primary subdomain `CopyField` can render earlier, but the add/verify
controls are hidden until running.

### Styling

Tailwind v4 with **semantic tokens only** (`bg-surface`, `text-content`,
`border-border`, `bg-primary`, `bg-danger`, etc.) — no raw colors, no `@apply`.
`cn()` for conditional classes. Icons from `lucide-react` (`Globe`, `Copy`,
`Check`, `AlertTriangle`, `Plus`, `Trash2`).

## References

- Parent epic: `fluxvale-i2q` (5/6 complete; this is the last child)
- Depends on (done): `fluxvale-i2q.5` (domain management API, PR #258)
- Backend resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/domain.ex`
- Pod detail page: `apps/web/src/pages/pods/[id].tsx` (main column ~L203-243)
- Generated types (already current): `apps/web/src/api/types.ts` (paths L519-803, schema L2785-2824)
- API patterns to mirror: `apps/web/src/api/{client.ts,hooks.ts,pod-types.ts}`
- Feature folder template: `apps/web/src/features/pods/`
- Component patterns: `PodActions.tsx` (ConfirmDialog+danger), `PodStatusBadge.tsx`
  (enum→Badge), `CreatePodForm.tsx` (react-hook-form+zod), `CopyField.tsx`
- Config: `apps/web/src/config.ts` (`domain`)

## Validation

- [ ] `npm run typecheck` passes
- [ ] `npm run lint` passes
- [ ] `npm run test` — new component/hook tests pass; coverage maintained
    - `CopyButton` unit test + story
- [ ] `npm run ci` (full gate) green locally
- [ ] Subdomain URL is visible and copyable on pod detail page
- [ ] Add custom domain dialog works end-to-end (create → `pending`)
- [ ] CNAME instructions are clear and copyable
- [ ] Verify moves status `pending → verified → active` (polled)
- [ ] Remove domain works (confirm dialog → DELETE → list refreshes)
- [ ] Error states surface `status_message` clearly
- [ ] Domain UI only shows when pod is `running`
- [ ] `types.ts` unchanged (already current) — no staleness CI failure

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-09
- **Closed at:** 2026-07-09
- **Merged via:** PR #268
- **Outcome:** Shipped the complete domain management UI — data layer (`api/domains`), a reusable `CopyButton` primitive (extracted from `CopyField`), the `features/domains/` components (DomainCard, AddDomainDialog, DomainRow, DomainStatusBadge), pod-detail-page integration, and a Bruno smoke suite closing the frontend↔backend wire-format gap. Web coverage +6.36%; CI green across Web CI, codecov/patch, and Smoke Tests.

### Delivery (single combined PR)

- **PR #268** — https://github.com/fluxvale/fluxvale/pull/268 — *Add domain management UI (data layer + components + CopyButton primitive)*
  - Data layer (`api/domain-types.ts`, `api/client.ts`, `api/hooks.ts`)
  - `CopyButton` primitive (+ refactor `CopyField`)
  - `features/domains/` (DomainCard, AddDomainDialog, DomainRow, DomainStatusBadge)
  - Pod detail page integration (Domains card, gated on `running`)
  - Bruno `domains/` smoke suite (list + create) + runner podId resolution
  - Three automated review rounds; all findings fixed.
