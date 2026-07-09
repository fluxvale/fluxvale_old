# beads Task: ebv — Document styler's rewrite of pipe-from-Ash code_interface bang fn

## Goal
Save future agents the investigation of styler's surprising (but valid) rewrite of pipes that start at an Ash code_interface bang function, via a one-line `apps/platform/AGENTS.md` note.

## Context
Filed by the ge3.2 session retrospective (PR #259). In the ge3.2 tests I wrote `Organization.read!(authorize?: false) |> Enum.filter(&...)`; `mix format` (styler) rewrote it to `[authorize?: false] |> Organization.read!() |> Enum.filter(&...)`. I spent time confirming this wasn't a bug. It recurs for any pipe starting at `read!/1`, `get!/1`, etc.

## Decisions
- Added a "Formatter (styler) quirks" section to `apps/platform/AGENTS.md` documenting the rewrite, why it's valid, and the workaround (bind the read to a variable first).

## Validation
- Docs-only change. CI green.

## References
- Originating session: PR #259 (fluxvale-ge3.2)
- Doc: `apps/platform/AGENTS.md` "Formatter (styler) quirks"

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-09
- **Merged via:** PR #263
- **Outcome:** Added a "Formatter (styler) quirks" section to `apps/platform/AGENTS.md` documenting styler's rewrite of a pipe starting at an Ash code_interface bang fn, plus the bind-to-variable workaround.
