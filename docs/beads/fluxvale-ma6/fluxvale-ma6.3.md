# beads Task: ma6.3 — Marketing Home page

## Goal

Migrate the public marketing home page (`apps/web/src/pages/home.tsx`) to library components and the brand gradient.

## Context

Third task of the Design System Adoption epic (`fluxvale-ma6`). The home page currently uses `Logo` + `Icon` but otherwise hand-rolls the header CTAs, hero, 3-up feature grid, and footer with raw classes. It is the primary marketing surface and the canonical place to use `bg-brand-gradient` (per `index.css`: "reserved for hero/marketing surfaces only (login, landing)").

Depends on `.1` (`Button asChild`) and `.2` (token sweep).

## Decisions

- Header nav CTAs + hero CTA → `<Button>` with `asChild`+`<Link>` (from `.1`).
- Hero background → `bg-brand-gradient`.
- Feature cards (3-up grid) → `<Card>` + `CardHeader`/`CardTitle`/`CardContent`.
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

- `pages/home.test.tsx` passes.
- Visual: matches the intent of `apps/web/src/prototypes/marketing.html`.
- Dark-mode check passes.
- `npm run ci` passes.

## Completion

- **Status:** Open
- **Claimed at:** —
