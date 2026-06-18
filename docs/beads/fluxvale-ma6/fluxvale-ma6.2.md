# beads Task: ma6.2 — Design-token sweep

## Goal

Replace every raw Tailwind color utility class in the existing app with semantic design-token utilities, so the app is dark-mode-ready and brand-consistent. No markup changes — pure class rename.

## Context

Second enabler of the Design System Adoption epic (`fluxvale-ma6`). The tokens shipped under `fluxvale-bz4.1` define semantic utilities (`bg-surface`, `text-content`, `border-border`, `bg-danger`, `bg-success`, etc.), but existing pages still use raw `bg-white` / `text-gray-*` / `bg-red-50` / `bg-green-*` / `bg-amber-*` / `bg-blue-*` / `bg-purple-*` / `border-gray-*`. This violates the token guideline and breaks dark mode.

## Codebase findings (verified against `apps/web/src/index.css`)

Total raw-class hits across in-scope trees: **~150 occurrences in 19 files** (count via `rg -c`).

### Token inventory (what actually exists)

Available semantic utilities in `index.css`:
`primary`, `primary-hover`, `primary-active`, `primary-muted`, `on-primary`, `accent`, `accent-secondary`, `surface`, `surface-raised`, `surface-sunken`, `content`, `content-muted`, `content-subtle`, `border`, `border-strong`, `ring`, `success`, `warning`, `danger`, `danger-hover`.

**Gaps discovered:**
- ❌ `danger-muted`, `success-muted`, `warning-muted` do **not** exist (only `primary-muted` exists). The original plan referenced these — they cannot be used without adding tokens.
- ❌ No `surface-strong` token for `bg-gray-200/300` backgrounds (used in `CreatePodForm`, `AuthenticatedLayout`, `home.tsx`).
- ❌ `text-amber-900/600` have no `text-warning-*` scale — `warning` is a single shade.

### Hex-value cross-reference (for correct mapping)

| Raw class        | Hex        | Closest semantic token                |
| ---------------- | ---------- | ------------------------------------- |
| `bg-white`       | #ffffff    | `bg-surface` (#ffffff)                |
| `bg-gray-50`     | #f9fafb    | `bg-surface-raised` (#f9fafb) ✅ exact |
| `bg-gray-100`    | #f3f4f6    | `bg-surface-sunken` (#f3f4f6) ✅ exact |
| `bg-gray-200`    | #e5e7eb    | none (border value, not a surface)    |
| `bg-gray-300`    | #d1d5db    | none (= `border-strong` value)        |
| `text-gray-900`  | #111827    | `text-content` (#111827) ✅ exact      |
| `text-gray-700`  | #374151    | `text-content-muted` (#6b7280) ⚠️ shift |
| `text-gray-600`  | #4b5563    | `text-content-muted` (#6b7280) ⚠️ shift |
| `text-gray-500`  | #6b7280    | `text-content-muted` (#6b7280) ✅ exact |
| `text-gray-400`  | #9ca3af    | `text-content-subtle` (#9ca3af) ✅ exact |
| `border-gray-100`| #f3f4f6    | `border-border` (#e5e7eb)             |
| `border-gray-200`| #e5e7eb    | `border-border` (#e5e7eb) ✅ exact     |
| `border-gray-300`| #d1d5db    | `border-border-strong` (#d1d5db) ✅ exact |

**Note:** The previous plan's mapping (`bg-gray-50/100 → bg-surface-sunken`) was wrong — `gray-50` actually equals `surface-raised`. Corrected below.

## Decisions

### D1 — Muted background tokens (`danger-muted`, `success-muted`, `warning-muted`) ❓ OPEN

These don't exist. Three options:

- **(a) Add the tokens** to `index.css` (light: `oklch` tint at ~12% over surface; dark: alpha-15%). Most consistent with the rest of the system; small additive change. (~15 min)
- **(b) Use Tailwind alpha modifiers** (`bg-danger/10`, `bg-success/10`). No new tokens, but the visual is weaker and won't match `Alert`/`EmptyState` which use the additive tint.
- **(c) Defer muted backgrounds** to per-page tickets (.3–.8) where `Alert`/`Badge` components replace the markup. Leaves ~25 raw classes temporarily.

**Recommendation:** (a) — add the tokens. `Alert`, `EmptyState`, and `Badge` already imply these semantics; the sweep should land cleanly without leaving raw classes behind.

### D2 — Dark backgrounds with no surface token (`bg-gray-200`, `bg-gray-300`) ❓ OPEN

Used in `CreatePodForm` (4×), `AuthenticatedLayout` (2×), `home.tsx` (1×). Options:

- **(a) Add `--surface-strong`** token (gray-200 / slate-800 in dark) to `index.css`. Handles both cleanly.
- **(b) Map to `border-border` / `border-border-strong`** since the hex values match border tokens. Semantically odd for a `bg-` class but no new tokens.
- **(c) Leave for per-page work** — flag with `// TODO(ma6.7)` etc.

**Recommendation:** (a) — add `--surface-strong`. These usages are dividers/separators in cards and a token fits better than a border-named class on a `bg-`.

### D3 — StatsGrid blue/purple icon tiles — DEFER

`bg-blue-100`, `bg-purple-100`, `text-blue-600`, `text-purple-600`, `text-green-600` in `features/dashboard/StatsGrid.tsx` are decorative icon tiles. Per the issue, StatsGrid is replaced by `ui/StatCard` in `.5`. **Leave as-is** with a `// TODO(ma6.5)` and exclude from validation regex.

### D4 — Scope of color-value shifts

`text-gray-700` (#374151) and `text-gray-600` (#4b5563) both collapse to `text-content-muted` (#6b7280). This is a deliberate token simplification — the design system has three text weights, not five. Acceptable; no new tokens needed.

### D5 — PodStatusBadge handling

`features/pods/components/PodStatusBadge.tsx` uses red/green/amber bg+text pairs (8 raw classes) for status. The structural replacement (with `ui/Badge`) is `.6`. For this sweep: **apply color-only renames** using `bg-success/10`, `bg-danger/10`, `bg-warning/10` (if D1=a, use the new muted tokens). The component goes away in `.6` anyway.

### D6 — Out-of-scope `components/ui/Label.test.tsx`

`Label.test.tsx` contains `text-red-500` (2×) as a test fixture for className merging. This is **out of scope** (under `components/ui/`) — leave as-is.

## Refined mapping table (post-decisions)

Assuming D1=a, D2=a:

| Raw                       | Semantic                              |
| ------------------------- | ------------------------------------- |
| `bg-white`                | `bg-surface`                          |
| `bg-gray-50`              | `bg-surface-raised`                   |
| `bg-gray-100`             | `bg-surface-sunken`                   |
| `bg-gray-200`             | `bg-surface-strong` *(new token)*     |
| `bg-gray-300`             | `bg-surface-strong` *(new token)*     |
| `text-gray-900`           | `text-content`                        |
| `text-gray-700/600/500`   | `text-content-muted`                  |
| `text-gray-400`           | `text-content-subtle`                 |
| `border-gray-100/200`     | `border-border`                       |
| `border-gray-300`         | `border-border-strong`                |
| `bg-red-50/100`           | `bg-danger-muted` *(new token)*       |
| `text-red-600/700/800`    | `text-danger`                         |
| `border-red-100/200`      | `border-danger` *(new token? or /20)* |
| `border-red-500`          | `border-danger`                       |
| `bg-red-500/600/700`      | `bg-danger`                           |
| `bg-green-50/100`         | `bg-success-muted` *(new token)*      |
| `text-green-600/700`      | `text-success`                        |
| `bg-green-500`            | `bg-success`                          |
| `bg-amber-50`             | `bg-warning-muted` *(new token)*      |
| `text-amber-600/700/800/900` | `text-warning`                     |
| `bg-amber-500`            | `bg-warning`                          |
| `border-amber-200`        | `border-warning` *(new token? or /20)* |
| `bg-blue-100`, `bg-purple-100`, `text-blue-600`, `text-purple-600` | **DEFER (D3)** |

## Token additions (if D1=a, D2=a)

Add to `:root` and `.dark` in `apps/web/src/index.css`:

```css
:root {
  --surface-strong: #e5e7eb;   /* gray-200 */
  --danger-muted:   #fef2f2;   /* red-50 */
  --success-muted:  #f0fdf4;   /* green-50 */
  --warning-muted:  #fffbeb;   /* amber-50 */
  --border-danger:  #fecaca;   /* red-200 */
  --border-success: #bbf7d0;   /* green-200 */
  --border-warning: #fde68a;   /* amber-200 */
}

.dark {
  --surface-strong: #1e293b;             /* slate-800 */
  --danger-muted:   oklch(70% 0.19 22 / 0.15);
  --success-muted:  oklch(70% 0.17 152 / 0.15);
  --warning-muted:  oklch(75% 0.18 70 / 0.15);
  --border-danger:  oklch(70% 0.19 22 / 0.3);
  --border-success: oklch(70% 0.17 152 / 0.3);
  --border-warning: oklch(75% 0.18 70 / 0.3);
}
```

Plus the matching `@theme inline` mappings (`--color-surface-strong`, `--color-danger-muted`, etc.) so Tailwind generates the utilities.

**Alternative:** skip the `border-danger/success/warning` tokens and use `border-danger/30` alpha syntax. Decision is part of D1.

## Execution order

1. **(If approved)** Add tokens to `index.css` (`surface-strong`, `*-muted`, optionally `border-*` for status).
2. Sweep per file, top-down by directory (`components/` → `features/` → `pages/`):
   - `components/ErrorBoundary.tsx`, `OfflineNotification.tsx`, `layout/AuthenticatedLayout.tsx`
   - `features/auth/`, `features/dashboard/` (skip StatsGrid color tiles), `features/pods/components/`
   - `pages/404.tsx`, `home.tsx`, `login.tsx`, `dashboard.tsx`, `index.tsx`, `pods/{index,new,[id]}.tsx`
3. Verify with the validation regex below.
4. Run `npm run ci`.
5. Manual dark-mode check on each page.

## Scope Boundaries

**IN scope:** Every file under `apps/web/src/{pages,features,components}` except `components/ui/**`.
**OUT of scope:** Markup/component changes (those happen in `.3`–`.8`); `components/ui/**`; StatsGrid color tiles (D3).

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Enabler for: `.3`–`.8` (can run in parallel with first migrations)
- Tokens: `apps/web/src/index.css`, `apps/web/src/components/ui/tokens.stories.tsx`
- Web AGENTS.md Tailwind section (semantic token rules)

## Validation

- `rg "bg-white|text-gray-|bg-red-|bg-green-|bg-amber-|border-gray-" apps/web/src/{pages,features,components}` returns 0 hits (excluding `components/ui/**` and the StatsGrid D3 exceptions).
- `npm run ci` passes.
- `npm run build-storybook` passes (no broken token references).
- Manual dark-mode check: toggle `.dark` on `<html>`; every page renders legibly.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #160
- **Outcome:** Swept ~150 raw Tailwind color utilities across 19 in-scope files (pages/features/components, excluding `components/ui/`) to semantic tokens. Added 7 new tokens to `index.css` (`surface-strong`, `danger-muted`, `success-muted`, `warning-muted`, `border-danger`, `border-success`, `border-warning`) with light + dark variants and `@theme inline` mappings. Added 14 new tests (ErrorBoundary, OfflineNotification, AuthenticatedLayout, DashboardHeader, GettingStartedCard, plus targeted PodActions/CreatePodForm cases) to close the codecov/patch gap and cover previously untested components. Only documented exceptions remain: StatsGrid's blue/purple/green icon-tile colors (deferred to ma6.5). All 396 tests pass, build succeeds, codecov/patch passes, coverage improved from 89.55% → 92.86% (+3.31%).
