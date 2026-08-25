# fluxvale-c9u — Gitignore stray *.coverdata files in apps/platform

## Goal
Stop stray per-module `*.coverdata` files from polluting `git status` / accidental commits after every `MIX_ENV=test mix coveralls.json` run.

## Context
Retro-spawned from fluxvale-bzf.1 (PR #269). `apps/platform/.gitignore` ignored `/cover/` but not the BEAM coverdata files Excoveralls drops directly into the app root (e.g. `Elixir.FluxVale.Mailer-12345.coverdata`). They showed as untracked and had to be `rm -f`'d before every commit to avoid `git add -A` staging them.

## Decisions
- Add `*.coverdata` to `apps/platform/.gitignore` alongside the existing `/cover/` coverage entry.

## Validation
- After the fix, creating a fake `*.coverdata` file leaves `git status` clean (gitignore matches it).

## Completion
- **Status:** In Progress
- **Claimed at:** 2026-07-09
