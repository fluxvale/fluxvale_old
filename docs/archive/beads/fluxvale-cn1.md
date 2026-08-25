# beads Task: cn1 — Split review-elixir-phoenix into separate Elixir and Phoenix skills

## Goal
Split the combined review-elixir-phoenix skill into two focused skills: one for pure Elixir and one for Phoenix web layer.

## Context
The original review-elixir-phoenix skill covered both Elixir language and Phoenix framework. We also have a dedicated review-ash-framework skill. Splitting makes each skill more focused and easier to maintain.

## Decisions

- **Two separate skills**: review-elixir and review-phoenix
- **review-elixir**: Pure Elixir language, OTP, testing, security, performance
- **review-phoenix**: Phoenix web layer (routing, HEEx, LiveView, controllers, channels)
- **Removed**: Old review-elixir-phoenix combined skill
- **Removed**: Ash Framework content from both (now in review-ash-framework)

## References
- Parent: Option C from fluxvale-e4b
- Related: review-ash-framework, review-elixir, review-phoenix

## Validation

- Two new skill files created
- Old combined skill removed
- Each skill covers its domain comprehensively

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-20
- **Merged via:** PR #56
- **Outcome:** Split review-elixir-phoenix into review-elixir and review-phoenix skills
