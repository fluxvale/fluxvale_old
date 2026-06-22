---
name: worktree-workflow
description: Instructs the agent to always use git worktrees for task isolation. Each task gets its own working directory + branch, keeping the main repo clean and enabling parallel work.
when_to_use: Activate at the start of any task that involves code/config changes. This skill replaces the traditional "checkout a feature branch in the main repo" pattern with a worktree-per-task pattern.
---

# Worktree Workflow

**Always do feature-branch work in a git worktree, not in the main working copy.** This keeps `main` clean (always at `origin/main`, never dirty), isolates each task's changes, and enables working on multiple tasks simultaneously.

## When to Use

Activate at the start of **every** task that creates a feature branch:

- Any code change (web, platform, infra)
- Any config/doc change that goes through a PR
- When the user says "start X" or "work on Y"

The ONLY exception: a truly trivial edit (one line) that you're already making on a clean feature branch in the main working copy.

## Why Worktrees

| Without worktrees                                                                | With worktrees                                            |
| -------------------------------------------------------------------------------- | --------------------------------------------------------- |
| One working copy; `git checkout` switches branches (disrupts any in-flight work) | Each task has its own directory; no switching             |
| Can only work on one task at a time                                              | **Multiple tasks in parallel** (each in its own worktree) |
| Stashing needed to context-switch                                                | No stashing — just work in a different directory          |
| Main working copy gets dirty if you edit before branching                        | Main is always clean (`HEAD` at `origin/main`)            |

## Step 1: Create the Worktree

When starting a task with beads ID `<id>` and a short description:

```bash
# From the main repo (e.g. ~/Work/FluxVale/fluxvale):
git fetch origin
git worktree add ../fluxvale-<id> -b <id>-<short-description> origin/main
cd ../fluxvale-<id>
```

This creates a new directory (sibling to the main repo) on a fresh branch off `origin/main`. The worktree shares the same `.git` object store (commits, refs) — only the working tree is separate.

**Naming convention:**

- Directory: `../fluxvale-<id>` (e.g. `../fluxvale-ma6.3`)
- Branch: `<id>-<short-description>` (e.g. `ma6.3-adopt-design-system-home-page`)

## Step 2: Set Up Dependencies

The worktree has its own working tree but shares `.git`. Dependencies need to be available:

### Web (`apps/web`)

Symlink `node_modules` from the main repo to avoid re-installing. **You must be inside the worktree's `apps/web/` directory** — the relative path below assumes that CWD:

```bash
cd apps/web
ln -s ../../../fluxvale/apps/web/node_modules node_modules
```

**Why three `../`?** The symlink lives at `<worktree>/apps/web/node_modules`. Relative paths resolve from the symlink's directory (`<worktree>/apps/web/`), so: `../` → `apps/`, `../../` → worktree root, `../../../` → the parent directory where both the worktree and main repo live as siblings (e.g. `~/Work/FluxVale/`). Then `fluxvale/apps/web/node_modules` reaches the main repo's `node_modules`.

**Verify it works** — a broken symlink fails silently (the directory listing shows the symlink, but Node can't resolve packages through it):

```bash
node -e "console.log(require.resolve('vitest/package.json'))"
```

If this prints a path, the symlink is correct. If it throws `MODULE_NOT_FOUND`, recreate the symlink with the right number of `../` levels.

Run `npm run typecheck` / `npm run lint` / `npm run test:run` — they work with symlinked `node_modules`.

### Platform (`apps/platform`)

Elixir deps are small; re-fetch:

```bash
cd apps/platform && mix deps.get
```

Or symlink `_build` + `deps` from the main repo if you want to skip recompilation.

### No deps needed for

- Infra (`infra/**`) — just `tofu`/`helm`/`ansible` (system-level tools, not per-project).
- Docs / skills / AGENTS.md — no deps at all.

## Step 3: Work in the Worktree

All file operations (edit, read, test, build) use the **worktree path** as the working directory. Use the `workdir` parameter on bash commands, or prefix paths:

```bash
# All commands run with workdir=../fluxvale-<id> (or absolute path)
npm run test:run           # runs in the worktree
npm run lint
npm run typecheck
```

The quality-gate Rust script works in the worktree — it reads coverage from `apps/web/coverage/` (relative) and runs `git diff origin/main` (the worktree shares the same `origin/main` ref).

## Step 4: Push, PR, Merge, Cleanup

```bash
# Push from the worktree
git push -u origin <branch>

# Create the PR (can be done from the worktree or the main repo)
gh pr create --title "..." --body "..."

# After the PR is merged, remove the worktree:
cd ~/Work/FluxVale/fluxvale   # back to the main repo
git pull origin main           # get the merged changes
git worktree remove ../fluxvale-<id>
git branch -d <branch>         # clean up the local branch ref
```

## Parallel Tasks

To work on multiple tasks simultaneously, create multiple worktrees:

```bash
git worktree add ../fluxvale-taskA -b taskA-description origin/main
git worktree add ../fluxvale-taskB -b taskB-description origin/main
```

Each worktree is fully independent — work on them in separate terminals/sessions without conflicts. The shared `.git` store means commits in one worktree are immediately visible in others (for `git log`, etc.).

### Beads DB sharing

The beads Dolt DB is shared across all worktrees (it's at a fixed location, not per-working-tree). Concurrent `bd` operations from different worktrees hit the same DB. This is generally safe (Dolt handles concurrent reads; writes are serialized by the single-writer nature of most operations). If you encounter a lock conflict, serialize the `bd` operations.

## Quick Reference

```bash
# List worktrees
git worktree list

# Create
git worktree add ../fluxvale-<id> -b <id>-<desc> origin/main

# Remove (after merge)
git worktree remove ../fluxvale-<id>

# Prune stale worktree metadata
git worktree prune
```

## References

- `branch-hygiene` skill — branch naming + merge rules (still apply; the worktree just replaces the `git checkout -b` step).
- `quality-gate` skill — the full quality gate runs in the worktree unchanged.
- `tofu-workflow` skill — tofu commands run in the worktree; the credential helper (`source infra/secrets/load-tf-env-authentik.sh`) works from any worktree.
