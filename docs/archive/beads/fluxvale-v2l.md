# beads Task: v2l — AGENTS.md: Document Ash resource module quirks

## Goal

Add a new subsection to `apps/platform/AGENTS.md` documenting three Ash resource
module quirks that caused friction during the `fluxvale-syz` session (PR #285),
so future agents don't repeat the same compile-test-debug cycles.

## Context

Three related friction points hit when working on the Token resource module
(`FluxVale.Identity.Token`):

1. **`Ash.Query.filter/1` macro does not expand inside resource modules.**
   Defining a function on `FluxVale.Identity.Token` that uses
   `Ash.Query.filter(expires_at < ^now)` fails with "misplaced operator ^now"
   and "undefined variable expires_at" — the Spark DSL compilation interferes
   with macro expansion.

2. **`AshAuthentication.TokenResource` exposes no generic `:read` action.**
   `Ash.Query.for_read(:read, %{})` on Token fails with "No such read
   action: :read". Available read actions are `:get_token`, `:read_expired`,
   `:revoked?`, `:get_confirmation_changes`.

3. **Token has no primary read action.** `Ash.get!(Token, jti)` and
   `Ash.read!(Token)` fail with "No primary action of type :read". Tests must
   use raw Ecto queries (`Repo.exists?`) or `for_read(:get_token, ...)`.

The canonical fix already exists in code: `Identity.Operations.prune_expired_tokens/1`
(`apps/platform/lib/flux_vale/domains/identity/operations.ex:24`) — it
`require Ash.Query` on the Operations module and uses `for_read(:read_expired, %{})`.
The docs should point to this as the reference.

This task is docs-only — no behavior change.

## Decisions

- **Location**: Add a new top-level section `## Ash Resource Module Quirks`
  immediately after the existing `## Ash Domain Conventions` section (before
  `## Migration Best Practices`). It is conceptually adjacent to "Ash Domain
  Conventions" and "Ash JSON:API Pitfalls" — agents reading one will read the
  others.
- **Three subsections** mirroring the three friction points, each with:
  - Symptom (the error message)
  - Cause (one-line explanation)
  - Fix (the pattern, with a short code example)
  - Reference (link to the canonical implementation in this repo)
- **Cross-reference the existing "Ash Domain Conventions" section**: the
  `filter/1` quirk is the *mechanical* reason business logic must live on the
  Operations module — not just a style preference. The new section makes the
  causal link explicit.
- **Scope**: Document the three known quirks only. Do not speculate about
  general Spark DSL macro limitations.
- **Code references**: Point to `apps/platform/lib/flux_vale/domains/identity/operations.ex`
  as the reference implementation that already follows the correct pattern.

## References

- Beads issue: `bd show fluxvale-v2l`
- Source session: `fluxvale-syz` (PR #285)
- Reference implementation: `apps/platform/lib/flux_vale/domains/identity/operations.ex:24`
- Token resource: `apps/platform/lib/flux_vale/domains/identity/resources/token.ex`
- Related existing section: `apps/platform/AGENTS.md` → "Ash Domain Conventions"

## Validation

- `mix precommit` is not applicable — this is a docs-only change to a `.md`
  file (no Elixir compilation involved).
- Visual review: confirm the three subsections match the actual error messages
  and the actual fix used in `operations.ex`.
- Anchor check: existing internal links in AGENTS.md still resolve (no broken
  anchors from the new section).
- CI: only the docs workflow runs (no platform/web jobs trigger on `.md`-only
  changes).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #297
- **Outcome:** Added "Ash Resource Module Quirks" section to `apps/platform/AGENTS.md`
  documenting the three Token-related friction points from `fluxvale-syz`, with
  the canonical `Identity.Operations.prune_expired_tokens/1` cited as reference.
