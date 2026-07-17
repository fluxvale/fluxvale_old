# beads Task: sbo — Frontend: show field name in JSON:API error messages

## Goal

Enrich API error messages so users see which field failed validation (e.g. `user_id is required`) instead of a bare `is required`.

## Context

When the Phoenix backend rejects a JSON:API request, it returns errors in the JSON:API error document format:

```json
{
  "errors": [
    { "detail": "is required", "source": { "pointer": "/data/attributes/user_id" } }
  ]
}
```

The frontend client (`apps/web/src/api/client.ts`) reads only `error.detail` and ignores `error.source.pointer`. The bare message (`"is required"`) then surfaces verbatim in forms like `CreatePodForm.tsx` (the `Alert` at line 414-424), giving the user no idea which field is at fault.

Fixing this at the client layer (where the error string is assembled) fixes **every** consumer automatically, since they all render `error.message`.

## Decisions

- **Fix in `executeRequest` (client.ts:126-136).** This is the single point where `ApiError.message` is built. Enriching it here propagates to all consumers (CreatePodForm, PodActions, domain forms, etc.) with no per-component changes.
- **Parse `source.pointer` for both attributes and relationships.** JSON:API uses `/data/attributes/<field>` and `/data/relationships/<field>`. Take the last path segment as the field name.
- **Message format: `<field> <detail>`.** Per the issue's explicit example: `/data/attributes/user_id` + `"is required"` → `"user_id is required"`. Keep the raw `snake_case` field name (no prettification) — matches the API contract and the issue's stated example, and avoids guessing which words to capitalize.
- **Graceful fallback.** If there's no `source.pointer`, or it doesn't match the `/data/(attributes|relationships)/` shape, fall back to the bare `detail` (current behavior). This preserves backward compatibility for non-field errors (auth, 500s, etc.).
- **Scope to `errors[0]` only.** The existing code only surfaces the first error; keep that behavior and just enrich it. Surfacing all errors is a separate UX concern, out of scope here.
- **Add a `extractFieldName(pointer)` helper** in client.ts for testability and readability, rather than inlining the parsing logic.

## References

- Issue: `fluxvale-sbo`
- Source of fix: `apps/web/src/api/client.ts` (`executeRequest`, lines 126-136)
- Consumer example: `apps/web/src/features/pods/components/CreatePodForm.tsx` (lines 413-424)
- Existing tests: `apps/web/src/api/client.test.ts` (the "throws ApiError on non-ok response" and "handles JSON parse error" cases establish the error-parsing test pattern)

## Validation

- `npm run test:run` — new unit tests for field-name extraction + integration test through `apiFetch` must pass
- `npm run typecheck` — no type regressions
- `npm run lint` — clean
- Expected test cases:
  - `source.pointer` = `/data/attributes/user_id` + detail `is required` → message `user_id is required`
  - `source.pointer` = `/data/relationships/cluster` + detail `must exist` → message `cluster must exist`
  - No `source.pointer` → message is bare detail (backward compat)
  - Pointer without a recognizable attribute/relationship segment → bare detail

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-17
- **Merged via:** PR #291
- **Outcome:** API client now prefixes the JSON:API field name from `source.pointer` to validation error messages; all consumers render `user_id is required` instead of a bare `is required`, with graceful fallback when no pointer is present.
