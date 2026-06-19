# beads Task: ma6.8 — Pod detail page

## Goal

Migrate the Pod detail page (`apps/web/src/pages/pods/[id].tsx`, ~297 lines) to library components.

## Context

Eighth task of the Design System Adoption epic (`fluxvale-ma6`). The detail page is the most markup-heavy page — multiple card panels, three `<dl>` description lists, a hand-rolled breadcrumb, env-var reveal toggles, and status/warning boxes.

Depends on `.1` (`Button asChild`, `PageHeader`, `Breadcrumbs` already exists) and `.2` (token sweep).

## Decisions

- **Breadcrumb → `ui/Breadcrumbs`** with a `renderItem` that renders a router `<Link to="/pods">Pods</Link>` for the first crumb and the pod name as the `aria-current="page"` current crumb. The old single "← Back to Pods" link is replaced → the `renders back link` test is updated to assert the breadcrumb link to `/pods`.
- **Three `<dl>` blocks (Configuration / Resources / Timeline) → `ui/Card` + `ui/DescriptionList`.** Conditional entries (Namespace, Subdomain "Not set", Storage "None") expressed via item filtering.
- **ClusterInfo → `ui/Card`.**
- **EnvVarValue: REJECT `ui/CopyField`, keep the local component.** `CopyField` uses variable-length `•` masking (would render "•••••" for "value", breaking the `getByText("••••••••")` assertion), a text "Reveal"/"Hide" control (no `aria-label="Show value"/"Hide value"`), and adds a copy-to-clipboard button (new feature, out of scope). Instead, migrate EnvVarValue's deprecated `Icon` (eye-on/eye-off) → `lucide-react` `Eye`/`EyeOff`, preserving the exact mask + aria-label behavior the tests pin.
- **Not-found box → `ui/Alert variant="danger"` + `ui/Button asChild` "Back to Pods"** (preserves the "Pod not found" / "Back to Pods" assertions).
- **Cluster-error box → `ui/Alert variant="warning"`** ("Failed to load cluster details").
- **Header kept custom** (h1 + `PodStatusBadge` + polling note + `PodActions`): the status-badge row doesn't fit `PageHeader`'s string `description`, and `.8` doesn't require `PageHeader`. Already token-compliant from `.2`.
- **Coverage:** apply the `.6`/`.7` lesson — run the local patch-coverage check before pushing. Rewriting the file makes several conditional branches patch lines (status_message, cluster-not-found, absent optional fields); add targeted tests so `codecov/patch` is green on the first CI run.

## Scope Boundaries

**IN scope:** `pages/pods/[id].tsx` and its test.
**OUT of scope:** New detail-page sections; real log streaming UI (the `LogViewer` domain component exists but wiring to a log stream is a separate feature).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild, PageHeader, Breadcrumbs), `.2` (token sweep)
- Target file: `apps/web/src/pages/pods/[id].tsx`

## Validation

- `pages/pods/[id].test.tsx` — 16/16 pass (incl. a new "absent optional fields + status message" test); full web suite 403/403, 0 unhandled errors.
- typecheck, lint (0 errors), format:check, build all green; quality-gate verdict READY TO COMMIT.
- **codecov/patch verified clean locally before push**: every `+` line is covered. Remaining uncovered lines in the file are pre-existing (`handleAction` branches, the not-found conditional) that this PR did **not** modify — confirmed by intersecting uncovered lines with the diff's added-line set (none overlap).
- Breadcrumb, description lists, not-found/cluster-error alerts, and the env-var reveal all asserted.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-19
- **Closed at:** 2026-06-19
- **Merged via:** PR #166
- **Branch:** `ma6.8-adopt-design-system-pod-detail`
- **Automated review:** CODE_REVIEW_APPROVED (no issues — a11y of breadcrumb/Alert/toggle, token compliance, keying, asChild correctness, and all loading/error/not-found/env-var flows verified).
- **Outcome:** Pod detail page migrated to the design-system library — `Breadcrumbs`, `Card`+`DescriptionList` panels, `Alert` (danger/warning/info), `Button asChild`; env-var reveal kept with lucide `Eye`/`EyeOff`. 403/403 tests + CI (incl. codecov/patch) green.
