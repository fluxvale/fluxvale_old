## Goal

Render a dynamic env var configuration section in the CreatePodForm based on the selected AppVersion's `configurable_env_vars` schema.

## Context

Child 3 of the "Configurable app environment variables via schema" epic (fluxvale-1pc). Depends on child .1 (schema exposed via JSON:API).

## Scope

**In scope:**
- Fetch `configurable_env_vars` schema from the selected AppVersion (via API)
- Render form fields dynamically based on schema:
  - `:string` → text input
  - `:integer` → number input
  - `:boolean` → toggle/checkbox
  - `secret: true` → password input
- Show labels, descriptions, placeholders
- Required field validation on the client side
- Pass env_vars in the create pod payload
- Only show the section when the AppVersion has configurable vars

**Out of scope:**
- Backend validation (child .2)
- Runtime env var editing

## Validation

- Form renders env var fields when AppVersion has a schema
- Form hides env var section when AppVersion has no schema
- Secret fields render as password inputs
- Required fields block form submission
- Env vars are included in the POST /api/json/pods payload

## References

- Parent epic: fluxvale-1pc
- Depends on: fluxvale-1pc.1
- CreatePodForm: apps/web/src/features/pods/components/CreatePodForm.tsx
- API client: apps/web/src/api/client.ts
- Types: apps/web/src/api/pod-types.ts

## Completion

- **Status:** Planning
- **Claimed at:** —
