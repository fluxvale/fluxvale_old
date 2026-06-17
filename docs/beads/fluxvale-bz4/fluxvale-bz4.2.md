# beads Task: bz4.2 — Brand Logo component & SVG assets

## Goal

Create a scalable, themeable Logo React component with inline SVG — replacing the current placeholder lightning-bolt logo — based on the FluxVale brand sheet.

## Context

Second foundation task of the Design System epic (`fluxvale-bz4`). The current `Logo.tsx` component (`apps/web/src/components/ui/Logo.tsx`) is a placeholder with a generic lightning bolt icon and hardcoded `bg-indigo-600`. It needs to be replaced with the real brand mark from the generated brand identity.

Brand identity (from ChatGPT brand sheet, Jun 16 2026):
- **Mark**: stylized flowing "F" composed of curved lines suggesting data flow / connectivity
- **Colors**: indigo `#6366F1` → violet `#8B5CF6` → cyan `#22D3EE` gradient
- **Wordmark**: "FluxVale" in Inter — "Flux" in solid color (content token), "Vale" in brand gradient
- **Tagline**: "Effortless self-hosting for modern teams"

Reference images:
- Brand sheet: `~/Downloads/ChatGPT Image Jun 16, 2026, 08_33_57 PM.png`
- Logo lockup: `~/Downloads/ChatGPT Image Jun 16, 2026, 10_56_19 PM.png`

Depends on `fluxvale-bz4.1` (tokens) for the gradient utility and color references.

## Decisions

### Implementation Approach

- **Inline SVG React component** — not an `<img>` asset. Benefits: scalable, themeable via `currentColor` and CSS variables, no extra HTTP request, crisp at all sizes.
- **Single `Logo` component with variants** via props, not separate components:
  - `variant="full"` — mark + "FluxVale" wordmark (default for app headers, nav)
  - `variant="mark"` — mark only (for favicon, app icons, compact spaces)
  - `variant="tagline"` — mark + wordmark + tagline (for auth pages, marketing)
- **Size prop**: `sm` (24px mark), `md` (32px mark, default), `lg` (48px mark).
- **Theme-aware**: wordmark "Flux" uses `fill="var(--color-content)"`, "Vale" uses the brand gradient via SVG `<linearGradient>`. Mark always uses brand gradient.

### SVG Mark Construction

The "F" mark is a stylized letterform with flowing curved elements. The SVG paths will be crafted to approximate the brand sheet's mark:
- Vertical stem with a gradient fill
- Flowing horizontal elements suggesting motion/connectivity
- ViewBox `0 0 32 32` for clean scaling
- Gradient definition with `id="fluxvale-gradient"` (indigo → violet → cyan)

### Wordmark Typography

- "FluxVale" rendered as SVG `<text>` or as HTML `<span>` elements adjacent to the mark
- Recommended: HTML `<span>` for better font rendering and accessibility (screen readers)
- "Flux" in `text-content` color (adapts to theme)
- "Vale" in brand gradient via `bg-brand-gradient bg-clip-text text-transparent` (Tailwind) or SVG gradient fill
- Font: Inter Bold/SemiBold

### Favicon

- Generate a `favicon.svg` (mark only) in `apps/web/public/`
- Optionally generate `favicon.ico` / `apple-touch-icon.png` from the SVG for broad browser support
- Update `index.html` `<link rel="icon">` references

### Accessibility

- Logo container has `aria-label="FluxVale"` when used as a link/landmark
- Wordmark text is real DOM text (not SVG) for screen readers
- Mark SVG has `role="img"` and `<title>FluxVale</title>`

## Scope Boundaries

**IN scope:**
- New `Logo.tsx` component with `variant` and `size` props
- Inline SVG mark with brand gradient
- Wordmark with Inter + gradient "Vale"
- `favicon.svg` asset + `index.html` update
- Replace all usages of old `Logo` component

**OUT of scope:**
- Design tokens (bz4.1) — consumed, not created here
- Storybook story for Logo (added in bz4.3)
- Authentik login page branding (separate epic `fluxvale-0vj`, task `0vj.10`)

## References

- Parent epic: `fluxvale-bz4` — planning doc at `docs/beads/fluxvale-bz4.md`
- Depends on: `fluxvale-bz4.1` (design tokens)
- Current Logo: `apps/web/src/components/ui/Logo.tsx`
- Brand sheet image: `~/Downloads/ChatGPT Image Jun 16, 2026, 08_33_57 PM.png`
- Logo lockup image: `~/Downloads/ChatGPT Image Jun 16, 2026, 10_56_19 PM.png`
- Related (separate epic): `fluxvale-0vj.10` — Authentik login page branding

## Validation

- `Logo` renders correctly in all three variants (`full`, `mark`, `tagline`) and all sizes
- Mark scales crisply (no pixelation) at 16px (favicon) through 64px
- Wordmark "Vale" shows brand gradient; "Flux" adapts to light/dark theme
- `favicon.svg` displays in browser tab
- `npm run typecheck` passes
- `npm run ci` passes

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-17
- **Closed at:** 2026-06-17
- **Merged via:** PR #154
- **Outcome:** Brand Logo component with inline SVG "F" mark (brand gradient indigo→violet→cyan), three variants (full/mark/tagline), three sizes (sm/md/lg), gradient wordmark via bg-clip-text, favicon.svg, 6 Storybook stories, 9 unit tests. Drop-in replacement for existing Logo usages.
