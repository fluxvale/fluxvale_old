# beads Task: sxu — Replace favicon with the FluxVale brand mark

## Goal
Swap the off-brand favicon for the actual Flux Stream brand mark.

## Context
The favicon (`apps/web/public/favicon.svg`) was an indigo/violet/cyan gradient shape that didn't match the FluxVale brand. The real mark is the amber squircle + double chevron defined in `src/components/ui/Logo.tsx`.

## Decisions
- Replace `favicon.svg` with the exact `Logo` mark (same `viewBox 0 0 48 48`, squircle `rx=12`, identical chevron coordinates + 0.55 opacity).
- Use the brand-500 `oklch(72% 0.17 55)` fill + white chevrons directly (favicons are standalone assets outside the token system; oklch keeps it pixel-identical to the in-app logo and is supported by evergreen browsers).

## Validation
- `npm run build` emits the new `dist/favicon.svg`; format check clean.
- CI + codecov/patch green (no code/test impact — static asset).

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #169
- **Branch:** `sxu-replace-favicon-with-brand-mark`
- **Outcome:** Favicon now matches the in-app `Logo` (amber squircle + double chevron).
