# beads Task: zky — Add authentik-branding skill (theming runbook)

## Goal
Capture the Authentik theming/branding workflow as a reusable agent skill.

## Decisions
- Chose a **skill** (`.agents/skills/authentik-branding/`) over a docs page — it's a repeatable operational workflow with non-obvious gotchas and an agent (not just a human) executes it; it sits alongside `live-server-testing`/`ansible-provisioning`.
- Contents: fnox/tofu credentials workflow; `authentik_brand` knobs; the accent-color technique (PF4 vars, `html:root` specificity, full primary + link palettes, `chomp()` drift fix, dark mode, shadow-DOM rule); provider-skew pitfall; validation. Registered in `AGENTS.md` skills table.

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #175
- **Branch:** `zky-authentik-branding-skill`
- **Outcome:** `authentik-branding` skill available; future Authentik branding work follows it automatically.
