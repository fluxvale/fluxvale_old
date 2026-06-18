# beads Task: ma6.3 — Marketing Home page

## Goal

Migrate the public marketing home page (`apps/web/src/pages/home.tsx`) to library components and the brand gradient.

## Context

Third task of the Design System Adoption epic (`fluxvale-ma6`). The home page currently uses `Logo` + `Icon` but otherwise hand-rolls the header CTAs, hero, 3-up feature grid, and footer with raw classes. It is the primary marketing surface and the canonical place to use `bg-brand-gradient` (per `index.css`: "reserved for hero/marketing surfaces only (login, landing)").

Depends on `.1` (`Button asChild`) and `.2` (token sweep).

## Decisions

- Header nav CTAs + hero CTA → `<Button>` with `asChild`+`<Link>` (from `.1`).
- **Hero background stays `bg-surface` — NOT `bg-brand-gradient`.** Deviation from the
  task doc's literal "Hero background → `bg-brand-gradient`": the hero headline uses
  `text-primary` ("Skip the infrastructure."), which would be amber-on-amber and
  illegible on the amber gradient. The `marketing.html` prototype also keeps the hero
  on plain `--bg`. The brand gradient remains reserved-but-unused on this surface;
  revisit if the headline color strategy changes. (Approved by engineer.)
- Feature cards (3-up grid) → `<Card>` + `CardHeader`/`CardTitle`/`CardContent`.
- Icons migrated `Icon` → `lucide-react`: `lightning`→`Zap`, `package`→`Package`,
  `time`→`Clock`, `log-in`→`LogIn`, `chevron-right`→`ChevronRight`. Removes the
  deprecated `Icon` import + its `no-restricted-imports` eslint-disable.
- Footer links → keep as plain `<a>`/`<Link>` but token-compliant (handled by `.2`).
- Preserve all copy/verbatim text and link targets.

## Scope Boundaries

**IN scope:** `pages/home.tsx` and its test.
**OUT of scope:** New marketing content; backend changes; other pages.

## References

- Parent epic: `fluxvale-ma6` — planning doc at `docs/beads/fluxvale-ma6.md`
- Depends on: `.1` (Button asChild), `.2` (token sweep)
- Design intent: `apps/web/src/prototypes/marketing.html`
- Target file: `apps/web/src/pages/home.tsx`

## Validation

- `pages/home.test.tsx` passes — 5/5 (all existing tests green).
- Full web suite: 396/396 pass.
- `npm run typecheck` — clean.
- `npm run lint` — 0 errors (30 pre-existing warnings, none in `home.tsx`).
- `npm run format:check` — clean.
- `npm run build` — succeeds.
- Coverage: `home.tsx` at 100% (stmts/branch/func/lines); quality-gate verdict READY TO COMMIT.
- Dark-mode: tokens already semantic from `.2`; no raw color classes introduced.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #161
- **Branch:** `ma6.3-adopt-design-system-home-page`
- **Automated review:** found + fixed heading-hierarchy regression (feature cards skipped h1→h3; added `sr-only` h2 section heading). CI re-passed.
- **Outcome:** Marketing home page migrated to the design-system library — `Button asChild` for header/hero CTAs, `Card`/`CardHeader`/`CardTitle`/`CardContent` for the feature grid, `lucide-react` icons replacing the deprecated `Icon`. All copy and link targets preserved; hero kept on `bg-surface` (documented deviation). 396/396 tests + CI green.
