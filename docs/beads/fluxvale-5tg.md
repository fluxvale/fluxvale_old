# fluxvale-5tg — Surface extras/schema-key collisions in CreatePodForm

## Goal

Prevent silent value loss when a user enters a free-form env var whose key collides with a schema field key in `CreatePodForm`.

## Context

Surfaced during review of PR #245 (fluxvale-1pc.3). When an AppVersion has a `configurable_env_vars` schema, the form shows both the schema-driven `ConfigurableEnvVars` section and a free-form `PodEnvVarEditor` for "Advanced" extras.

The collision path (traced through merged code):

1. User types a schema key (e.g. `SMTP_HOST`) into the Advanced editor.
2. `PodEnvVarEditor.updateParent` emits `{ SMTP_HOST: "my-value" }`.
3. Controller `merge` runs `{ ...ev, ...sv }` — **schema values overwrite extras** (CreatePodForm.tsx:364), dropping the user's value.
4. On next render, the split at CreatePodForm.tsx:360-363 routes `SMTP_HOST` into `schemaValues` (it's a schema key), so the row **vanishes from the Advanced editor**.
5. No error shown; submit proceeds with the schema value silently.

## Decisions

- **Extend `PodEnvVarEditor` with a `reservedKeys?: string[]` prop** rather than blocking in the Controller merge. The editor already has duplicate-key detection (lines 120-133) that flags keys + blocks submit via `onErrorChange`. Reusing that mechanism keeps all key-conflict UX in one component.
- **Error message:** "Reserved key" (distinct from "Duplicate key") so the user understands the key is claimed by the schema section, not a within-editor duplicate.
- **`onErrorChange` already wired:** the existing `setHasEnvVarError → submitDisabled` flow gates submit; no new plumbing in `CreatePodForm`.
- **Scope is the schema-split path only.** The non-schema branch (no `configurable_env_vars`) has no reserved keys — the editor is used standalone, `reservedKeys` defaults to `[]`.

## Plan

1. **`PodEnvVarEditor.tsx`** — add `reservedKeys?: string[]` prop (default `[]`); compute `reservedCollisions` alongside `duplicateKeys`; any row whose trimmed key is in `reservedKeys` gets a "Reserved key" error and contributes to `onErrorChange(true)`.
2. **`CreatePodForm.tsx`** — pass `reservedKeys={Object.keys(configurableEnvVarSchema)}` to the Advanced `PodEnvVarEditor` (only in the `hasConfigurableSchema` branch).
3. **Tests:**
   - `PodEnvVarEditor.test.tsx` — typing a reserved key shows "Reserved key" error and fires `onErrorChange(true)`.
   - `CreatePodForm.test.tsx` — typing a schema key in the Advanced editor blocks submit (integration).

## Scope

**In scope:** `PodEnvVarEditor.tsx` (prop + detection), `CreatePodForm.tsx` (pass schema keys), tests for both.

**Out of scope:** The schema-driven section itself (done in 1pc.3); non-schema editor path (no reserved keys).

## References

- `apps/web/src/features/pods/components/PodEnvVarEditor.tsx:120-133` — duplicate-key detection to extend
- `apps/web/src/features/pods/components/CreatePodForm.tsx:351-393` — schema-aware Controller split + merge

## Completion

- **Status:** Planning
