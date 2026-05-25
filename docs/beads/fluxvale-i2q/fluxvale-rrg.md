# beads Task: rrg — Task i2q.5: Domain Management UI

## Goal

Frontend components for viewing and configuring pod domains: primary subdomain display, custom domain add/remove flow, and TLS status indicators.

## Context

This is the user-facing surface for the domain management API (`fluxvale-j61`). It lives on the pod detail page and in a modal/dialog for adding domains.

## Decisions

- **Primary subdomain display**: Show the full URL (`https://hidden-waterfall-4821.fluxvale.app`) on the pod detail page with a copy-to-clipboard button
- **Add custom domain flow**:
  1. Click "Add Custom Domain" → modal opens
  2. Input domain name
  3. Show CNAME instructions: "Point `myapp.example.com` CNAME to `hidden-waterfall-4821.fluxvale.app`"
  4. User confirms they've configured DNS
  5. Backend validates CNAME → creates domain → polls for status
  6. Show TLS status: Pending → Active (or Error with reason)
- **Remove custom domain**: Confirmation dialog → DELETE to API → refresh list
- **Error states**: Clear messaging for common failures (DNS not pointing to us, cert issuance failed, Let's Encrypt rate limit)
- **Styling**: Use existing project patterns (Tailwind, ConfirmDialog, TanStack Query)

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-j61` (domain management API)
- Pod detail page: `apps/web/src/pages/pod-detail.tsx` (or similar)
- API types: Regenerate from OpenAPI after API changes
- Components: `ConfirmDialog`, `PodActions` patterns

## Validation

- [ ] Subdomain URL is visible and copyable on pod detail page
- [ ] Add custom domain modal works end-to-end
- [ ] CNAME instructions are clear and accurate
- [ ] TLS status updates correctly (pending → active)
- [ ] Remove domain works and updates UI
- [ ] Tests pass with coverage maintained
- [ ] TypeScript types are up to date

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
