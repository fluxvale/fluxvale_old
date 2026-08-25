# beads Task: 4v6 — AGENTS.md: Document domain-module convention (thin defdelegate interface)

## Goal

Add a convention note to `apps/platform/AGENTS.md` establishing that Ash domain
modules (`use Ash.Domain`) must be thin interfaces — only `defdelegate` to an
`<Domain>.Operations` module, never direct function definitions — so future
agents replicate the `Billing.Operations` pattern rather than the legacy
`Accounts` one.

## Context

Surfaced from the `fluxvale-syz` session (PR #285): the agent defined
`prune_expired_tokens/1` directly on `FluxVale.Identity`, and the engineer had
to redirect it to `FluxVale.Identity.Operations` + `defdelegate`. The codebase
has two conflicting patterns and no AGENTS.md guidance picks the canonical one:

- **Billing / Identity (canonical):** orchestration in `<Domain>.Operations`,
  exposed via `defdelegate` on the domain. See `domains/billing.ex:36-40`
  (`defdelegate ... to: Operations`) and `domains/identity.ex:19`.
- **Accounts (legacy):** `provision_personal_org/1` defined directly on
  `FluxVale.Accounts` (`domains/accounts.ex:48`). `fluxvale-3th` tracks its
  refactor; until then, an agent encountering Accounts first will copy it.

A convention note prevents the next agent from making the same mistake.

## Decisions

- **New top-level section**, not a subsection of an existing one. There is no
  existing "Ash/domain patterns" section in `apps/platform/AGENTS.md`; the
  Ash-adjacent sections are `## Migration Best Practices` and
  `## Ash JSON:API Pitfalls`. A dedicated `## Ash Domain Conventions` section is
  more discoverable than burying it under a pitfall/DB heading.
- **Placement:** immediately before `## Migration Best Practices` (line 409),
  grouping it with the other data/domain-layer sections.
- **Scope is docs-only.** No code refactor in this task — `fluxvale-3th` owns the
  Accounts refactor. The note will explicitly mark Accounts as legacy and
  cross-reference `fluxvale-3th`.
- **Content covers:** (a) the thin-interface rule, (b) the
  `<Domain>.Operations` + `defdelegate` pattern with a Billing reference,
  (c) the Accounts legacy caveat pointing at `fluxvale-3th`, (d) a one-line
  rationale (keeps the domain a clean interface; system ops run with
  `authorize?: false`).
- **No tests/CI changes** — AGENTS.md is documentation; the validation is the
  note existing and being accurate against the current code.
- **Hybrid enforcement (added mid-task, per engineer direction):** the rule is
  kept in AGENTS.md for *authoring-time* prevention (always-on context) **and**
  a one-line enforcement check was added to the `review-ash-framework` skill's
  checklist (new `### Domain Structure` subsection) for *review-time* detection.
  Rationale: the `fluxvale-syz` bug was an authoring mistake; AGENTS.md prevents
  it at write-time, the review skill catches it as defense-in-depth. The two
  pieces are interdependent (the skill references the AGENTS.md section), so
  they ship in the same PR.

## References

- Beads issue: `fluxvale-4v6`
- Originating session: `fluxvale-syz` (PR #285)
- Accounts refactor: `fluxvale-3th` (P3, open)
- Code:
  - `apps/platform/lib/flux_vale/domains/billing.ex:36-40` (canonical defdelegate)
  - `apps/platform/lib/flux_vale/domains/billing/operations.ex` (Operations module)
  - `apps/platform/lib/flux_vale/domains/identity.ex:19` (canonical defdelegate)
  - `apps/platform/lib/flux_vale/domains/identity/operations.ex` (Operations module)
  - `apps/platform/lib/flux_vale/domains/accounts.ex:48` (legacy direct def)

## Validation

- The new `## Ash Domain Conventions` section renders correctly at
  `apps/platform/AGENTS.md:409`, placed between `<!-- phoenix:liveview-end -->`
  and `## Migration Best Practices`.
- Verified against current code: `domains/billing.ex:36-40`,
  `domains/identity.ex:19` (canonical `defdelegate`); `domains/accounts.ex:48`
  (legacy direct `def`). References resolve.
- Base fast-forwarded to `origin/main` (fec64b0) before commit — only divergent
  upstream files were `infra/flux/*/kustomization.yaml` (no overlap).
- Docs-only change: no compile/lint/test/coverage gates apply. Includes the
  `review-ash-framework` skill edit (`.agents/skills/**` — also docs-only per
  quality-gate decision tree).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-17
- **Closed at:** 2026-07-17
- **Merged via:** PR #295
- **Outcome:** Hybrid enforcement of the domain-module convention. (1) Added `## Ash Domain Conventions` section to `apps/platform/AGENTS.md` documenting the thin-interface / `defdelegate` → `<Domain>.Operations` rule, flagging `Accounts` as legacy (cross-ref `fluxvale-3th`), and explaining the rationale. (2) Added a `### Domain Structure` checklist item to `.agents/skills/review-ash-framework/SKILL.md` so the review skill enforces the rule as defense-in-depth.
