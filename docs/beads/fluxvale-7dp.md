# beads Task: 7dp + cgr8 — Quality-gate retro fixes (single PR)

## Goal

Ship the two recurring friction fixes from the m9v session retro in one PR:
1. **fluxvale-7dp** — the React/Vite review skill should flag `as unknown as ReturnType<typeof hooks.useX>` mock casts as type-silencing (the "unknown is cheating" gap).
2. **fluxvale-cgr8** — the quality-gate script reports a misleading `✅ … delta: +0.00%` when no coverage baseline exists, making the local delta gate silently inert.

## Context

Both were filed by the session-retrospective after PR #326. 7dp is the higher-value one: both `quality-gate` Step 10's automated review and the `review-typescript-react-vite` skill returned CODE_REVIEW_APPROVED for a PR full of wholesale `as unknown as` casts, so the engineer had to catch it manually. cgr8 is low-severity (CI CodeCov backstops coverage), but the misleading green check is worth fixing honestly.

## Decisions

### 7dp — straightforward skill-doc addition
Add a checklist item under the `review-typescript-react-vite` SKILL.md **Testing → Mocking** section: flag wholesale `as unknown as ReturnType<typeof hooks.useX>` / `as ReturnType<typeof hooks.useX>` casts on mock objects as a **type-silencing smell**. The preferred pattern is the typed factories `createMockQuery`/`createMockMutation` in `src/test/utils.tsx` (whose overrides ARE type-checked — typos/wrong shapes caught). A narrow value cast (e.g. `someString as unknown as Error` to exercise a defensive fallback) is acceptable when justified by a comment; the smell is *wholesale object casts that bypass typing the mock*. Note that the factories hold the single legitimate internal `as` escape hatch for TanStack's discriminated-union result types.

Also add a one-line cross-reference from `quality-gate` Step 10 (which invokes the review skill) so the automated-review prompt is aware.

### cgr8 — DEVIATE from the issue's "auto-save baseline" recommendation
The retro issue proposed having the script auto-save the current run's coverage as the baseline when none exists. **Reading the Rust code (`load_baseline` / `generate_report` in `main.rs`) shows this is incorrect**: the baseline must be **main's** coverage, but auto-save would capture the **branch's** coverage, which is wrong for any code PR that changes coverage. So auto-save would trade a misleading ✅ for an incorrect delta.

Instead, the fix is to make "no baseline" **honest**:
- In `generate_report`, when a baseline field is `None`, print `ℹ️` (not `✅`) with the message `no baseline — run \`quality-gate --save-baseline\` against main to enable delta comparison`, instead of `✅ … (main: no baseline, delta: +0.00%)`. The verdict stays **non-blocking** when there's no baseline (can't compare → don't block), but it no longer fakes a pass.
- The patch-coverage check already works independently of the baseline (it catches uncovered added lines), so coverage protection is not weakened.
- Update the `quality-gate` SKILL.md Step 4b to make the bootstrap step prominent (it already documents the procedure; just emphasize that "no baseline" is expected on a fresh checkout and the delta is intentionally non-blocking until bootstrapped).

**Deferred follow-up (not in this PR):** a CI job that regenerates + commits `.coverage-baseline.json` on every merge to main, so the delta is always meaningful with no manual bootstrap. That's the fuller "option 1" fix and bigger scope; the low severity doesn't justify it in this PR.

### Scope
- **In:** `.agents/skills/review-typescript-react-vite/SKILL.md`, `.agents/skills/quality-gate/SKILL.md` (Step 4b note + Step 10 cross-ref), `.agents/skills/quality-gate/scripts/quality-gate/src/main.rs` (the ℹ️ messaging).
- **Out:** CI-managed baseline (deferred), any change to the verdict/blocking behavior.
- **No live servers, no app code, no tests** (skill docs + the Rust script's own `cargo build` is the only build gate).

## References
- Retro issues: `fluxvale-7dp`, `fluxvale-cgr8` (filed from the m9v retro, PR #326)
- review skill: `.agents/skills/review-typescript-react-vite/SKILL.md` (Testing → Mocking)
- quality-gate script: `.agents/skills/quality-gate/scripts/quality-gate/src/main.rs` (`load_baseline` L439, `generate_report` L475)
- Mock factories established in m9v: `apps/web/src/test/utils.tsx`

## Validation
- **7dp:** checklist item added under `review-typescript-react-vite` → Testing → Mocking, with a BAD/GOOD example pointing at the typed factories; cross-ref added in `quality-gate` Step 10. A re-review of m9v's first commit with this item would flag the wholesale casts instead of approving.
- **cgr8:** verified live — with no `.coverage-baseline.json`, the script now prints `ℹ️ Web: 96.03% (no baseline — run with --save-baseline against main to enable delta comparison; not blocking)` and a non-blocking READY verdict (was a misleading `✅ … delta: +0.00%`). With a baseline present, the normal `✅ Web: … (main: 96.03%, delta: +0.00%)` line is unchanged.
- `cargo build` + `cargo fmt --check` both clean. (Also picked up one pre-existing unrelated fmt wrap in `main.rs:246`.)

## Completion
- **Status:** Closed (PR open, awaiting review/merge)
- **Claimed at:** 2026-08-06
- **Merged via:** PR #330 — https://github.com/fluxvale/fluxvale/pull/330
- **Closes:** fluxvale-7dp and fluxvale-cgr8
