# fluxvale-47i — Improve pod deploy wait UX: DeploymentStepper + elapsed timer + auto-navigate

**Priority:** P2 · **Type:** UX · **Single PR**

## Goal

Transform the pod-deploy wait from "static status-label swaps + generic
'Polling for status updates…' text" into a visible journey: a progress
stepper showing how far the deploy has progressed, an elapsed-time anchor
("Started 47s ago"), and an auto-land on the pod detail page immediately
after the user clicks Deploy.

## Context

The wait during a deploy (`pending → deploying → starting → running`,
~70s for a typical image like Kavita) currently gives the user almost no
feedback. There's a status badge that swaps labels, a generic
`status_message` ("Deployed to Kubernetes; awaiting readiness"), and a
static "Polling for status updates…" line. After PR #316 the URL also
shows "Not ready" until live. Nothing tells the user *where* in the
journey they are, *how long* it has been, or whether the deploy is
actually progressing vs hung.

Compounding it: `CreatePodForm.tsx:197` navigates to `/pods` (list view)
on a successful create+deploy — stranding the user on the list when the
natural post-deploy UX is to *watch the deploy happen*. The error path
(line 203) already navigates to `/pods/${id}`; only the success path is
wrong.

Three levers, all pure frontend, all small:

1. **`DeploymentStepper` already exists but is unused** —
   `apps/web/src/components/ui/DeploymentStepper.tsx` is built, tested,
   has Storybook stories (in-progress, completed, failed, skipped), and
   supports per-step `pending`/`active`/`done`/`error`/`skipped` status.
   It just isn't wired into any page.
2. **`pod.deployed_at` already exists** — set when the deploy action
   flips to `:deploying` (PR #293 / `fluxvale-ozu.4`). Lets us compute
   elapsed time without new backend work.
3. **Auto-navigate is a one-line fix** — see Context.

## Decisions

- **New wrapper component `PodDeployStepper`** rather than inlining the
  mapping in `[id].tsx`. Rationale: the mapping from `PodStatus` →
  `DeploymentStep[]` is non-trivial (4 steps, 6 pod states, error
  handling); isolating it keeps `[id].tsx` readable and makes the
  mapping unit-testable. Place at
  `apps/web/src/features/pods/components/PodDeployStepper.tsx`.
- **Four steps:**
  1. **Create pod** — done once the pod record exists (always `done` for
     the detail page, since you can't render detail without a record).
  2. **Apply Kubernetes manifests** — `active` during `:deploying`,
     `done` once `:starting` or later.
  3. **Wait for health probes** — `active` during `:starting`, `done`
     once `:running`.
  4. **Pod is live** — `done` when `:running`. Never `active` (it's the
     terminal step — when reached, the deploy is done).
- **Show stepper only during transitional + error states.** Hide for
  `:running`/`:stopped` — once live, the badge + clickable URL (PR #316)
  are enough; the detail page should be clean for the common case
  (viewing a running pod). Show for `:pending`/`:deploying`/`:starting`
  (the wait this PR targets) and `:error` (where the visual "this is
  where it broke" is useful alongside the existing `status_message`
  Alert).
- **Error step:** mark step 3 (Wait for health probes) as `error` for
  any `:error` status. Rationale: the backend's `status_message`
  already explains *why*; the stepper just shows *where* in the journey
  the failure surfaced. Most errors (crash-loop, failed readiness,
  progress deadline) surface at step 3; deploy-time errors (bad image,
  quota) would more correctly mark step 2, but we don't have step-level
  history — keeping it simple and consistent.
- **Elapsed timer:** inline `useEffect` + `useState` in
  `PodDeployStepper`, ticking every 1s, computing
  `Math.floor((Date.now() - deployed_at.getTime()) / 1000)`. Display
  "Started Xs ago" under the stepper title. Hide once `:running`.
  - **Formatting:** "< 1m" for 0-59s, "Xm Ys" for 60s-59m59s, "Xh Ym"
    beyond. Caps at hours (deploys that take >1h are usually broken).
- **Auto-navigate fix:** `CreatePodForm.tsx:197` changes from
  `navigate("/pods")` to `navigate(\`/pods/${createdPodId}\`)`. Aligns
  the success path with the existing error path (line 203). User now
  always lands on the detail page where they can watch the stepper.
- **Stepper title:** `"Deploying {pod.name}…"` while in flight,
  `"Deploy failed"` on error. Matches the existing
  `DeploymentStepper.stories.tsx` convention.
- **Replace or augment "Polling for status updates…" text:** replace.
  The stepper's active spinner already conveys "we're checking"; the
  elapsed timer conveys "for this long". Keeping the static text would
  be redundant. The list-page (`pages/pods/index.tsx`) version of the
  text stays (the list view doesn't get a stepper — it's a summary
  view).
- **Skip the list-page (`PodCard`) stepper.** PodCard is a compact
  summary; a stepper would crowd it. The card's existing badge + the
  fact that clicking it lands on the detail page (where the stepper
  lives) is sufficient. Revisit if the card-only deploy wait feels
  painful in practice.

## Scope Boundaries

**In scope:**
- New `PodDeployStepper.tsx` + tests (status→steps mapping, elapsed
  timer, hide-on-terminal).
- Wire into `pages/pods/[id].tsx` (replace "Polling for status
  updates…" line; show only during transitional + error).
- `CreatePodForm.tsx:197` navigate target swap + test update.
- `[id].test.tsx` updates for the new stepper markup.

**Out of scope:**
- Backend changes (no richer `status_message` text per state — that's a
  follow-up if the stepper isn't enough).
- List-page (`PodCard`) stepper — keep the card a summary.
- Live log streaming — separate epic (`fluxvale-oge`).
- Skeleton URL preview — the "Not ready" text from PR #316 is
  sufficient.

## References

- Existing component: `apps/web/src/components/ui/DeploymentStepper.tsx`
- Existing stories: `apps/web/src/components/ui/DeploymentStepper.stories.tsx`
  (in-progress, completed, failed, skipped patterns to mirror)
- Deploy navigation: `apps/web/src/features/pods/components/CreatePodForm.tsx:197`
- Pod detail insertion point: `apps/web/src/pages/pods/[id].tsx:179`
- Status enum source of truth: `apps/web/src/api/pod-types.ts`
  (`PodStatus`, `TRANSITIONAL_POD_STATUSES`)
- `deployed_at` field: added in `fluxvale-ozu.4` (PR #293), already in
  `PodAttributes`
- Prior UX fix in the same area: `fluxvale-2te` (PR #316) — clickable
  URL + "Not ready" gate

## Validation

- `npm run lint`, `format:check`, `typecheck`, `test:coverage`, `build`
  all green.
- `PodDeployStepper.test.tsx` covers:
  - Each pod status maps to the right step states (pending, deploying,
    starting, running, error).
  - Elapsed timer renders "Started Xs ago" while in flight, hides on
    terminal.
  - Component returns null for `:running`/`:stopped` (stepper hidden).
- `[id].test.tsx`: existing "renders polling indicator" tests updated
  to assert the stepper's presence instead (or in addition).
- `CreatePodForm.test.tsx`: the navigate-to-list assertion becomes
  navigate-to-detail.
- Manual: create+deploy a pod, land on detail page, watch the stepper
  progress through `pending → deploying → starting → running` with the
  elapsed timer ticking. Verify failure case shows the error step.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-23
- **Merged via:** PR #321 — https://github.com/fluxvale/fluxvale/pull/321
- **Outcome:** PodDeployStepper component wraps the existing DeploymentStepper with a `PodStatus` → step-state mapping + elapsed timer (`deployed_at`-based, 1s tick). Wired into pod detail page (replaces "Polling for status updates…" text); shown only for `pending`/`deploying`/`starting`/`error`, hidden for terminal states. CreatePodForm success path now navigates to `/pods/:id` instead of `/pods` so the user lands where they can watch the deploy. 9 new tests + 4 existing tests updated.
