# beads Task: 4wi — Theme Authentik flow accent to FluxVale amber

## Goal
Recolor the Authentik flow UI accent (primary buttons, links, inputs) from default blue to FluxVale amber.

## Decisions / findings
- Mechanism: `authentik_brand.fluxvale.branding_custom_css` (the field IS supported on the 2026.5.0 provider — earlier failure was on 2025.2.0).
- Authentik's flow CSS is PF4-based, defining the primary + link palettes at `:root` with a blue `oklab(...)` value. A `:root` override ties on specificity and loses on source order → **nothing** changed.
- Fix: use the higher-specificity **`html:root`** selector to win, and override the FULL PF4 primary palette (incl. `--dark-100`, the most-used) + the active colors + the **separate `--pf-global--link--*` palette** (links don't inherit from primary). Plus an `html:root[data-theme="dark"]` block with lighter amber.
- CSS variables (not selectors) because Authentik's flow UI is Lit web components with shadow DOM — custom properties pierce, class selectors don't.
- `chomp()` strips the heredoc's trailing newline to match Authentik's stored format (no trailing newline) → avoids a perpetual plan diff.

## Validation (live id.fluxvale.com)
- `tofu apply` applied; post-apply `tofu plan`: "No changes" (zero drift).
- Verified visually: primary button, inputs, and links all render FluxVale amber in light + dark themes.

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #174
- **Branch:** `4wi-authentik-accent-color`
- **Outcome:** Authentik flow accent fully themed to FluxVale amber. Completes the Authentik branding set (title + logo + favicon via 0vj.10, background via 537, accent via 4wi).
