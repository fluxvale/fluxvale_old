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

**Before creating, check for an existing worktree/branch for this task** — don't duplicate work from memory:

```bash
git worktree list                                       # is there already a fluxvale-<id> worktree?
git branch -a | grep -F "<id>"                          # does the branch already exist?
gh pr list --state all --head "<id>-<short-description>" # is there already an open/merged PR?
```

If any exist, resume that worktree/PR instead of creating a new one.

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

Symlink `node_modules` from the main repo to avoid re-installing. Use `git rev-parse --git-common-dir` to resolve the main repo path dynamically — this works regardless of how deep the worktree is nested, so there's no `../` counting to get wrong:

```bash
cd apps/web
ln -s "$(dirname "$(git rev-parse --git-common-dir)")/apps/web/node_modules" node_modules
```

`git rev-parse --git-common-dir` returns the shared `.git` directory (e.g. `~/Work/FluxVale/fluxvale/.git`); `dirname` strips the `.git` to get the main repo root.

**Verify it works** — a broken symlink fails silently (the directory listing shows the symlink, but Node can't resolve packages through it):

```bash
node -e "console.log(require.resolve('vitest/package.json'))"
npx --no-install openapi-typescript --version
```

If both print output, the symlink is correct. If either throws `MODULE_NOT_FOUND` or `command not found`, the symlink is broken — re-run the `ln -s` command above. **The `openapi-typescript` check is critical**: without it, `npm run generate-types` silently fails (the `sh: openapi-typescript: command not found` error is easy to miss in verbose output), producing a stale `types.ts` that CI's staleness check catches.

Run `npm run typecheck` / `npm run lint` / `npm run test:run` — they work with symlinked `node_modules`.

### Platform (`apps/platform`)

Re-fetch deps and compile fresh — this is reliable and fast (~30s for deps, ~1-2 min compile):

```bash
cd apps/platform && mix deps.get && mix compile
```

**Do NOT symlink `_build` from the main repo.** The symlinked `_build` directory is frequently stale or compiled for a different source SHA, causing hard compilation errors (e.g. `exited in: :gen_server.call(:elixir_code_server, ...)` / `no process`). Symlinking `deps` alone (without `_build`) can work to skip the dep fetch, but a clean `mix deps.get` is safer and rarely the bottleneck.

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

> **First-push gotcha:** `git worktree add ... -b <branch> origin/main` sets the
> new branch's upstream to `origin/main`. So a bare `git push` — and even
> `git push -u origin <branch>` — tries to push to remote **`main`** and is
> rejected (`! [rejected] <branch> -> main (non-fast-forward)`). Always push with
> an explicit refspec: `git push -u origin HEAD:<branch>` (this also sets the
> upstream to the branch's own remote ref). This has bitten multiple sessions.

> **Syncing-with-main gotcha (the flip side of the first-push gotcha):** once
> `git push -u origin HEAD:<branch>` has set the branch's upstream to its own
> remote ref (`origin/<branch>`), a bare `git pull --rebase` syncs with that
> branch's own remote — **NOT with `main`**. If other PRs merged to main during
> your session, bare `git pull --rebase` will *not* pick them up; the branch
> stays based on stale main, and `gh pr view` will start showing main's commits
> (#NNN) as part of your PR diff. To rebase onto the latest main explicitly:
> ```bash
> git fetch origin
> git rebase origin/main      # explicit; do NOT use bare `git pull --rebase`
> # or equivalently:
> git pull --rebase origin main
> ```
> Concrete case (PR #305, 2026-07-22): a bare `git pull --rebase` after a
> rejected push rebased against the branch's own remote, leaving the PR diff
> contaminated with four unrelated main commits (#303/#304/#306/#307). Recovery
> required `git reset --hard origin/main && git cherry-pick <my-commits>` +
> force-push. Always use `git rebase origin/main` (or `git pull --rebase origin
> main`) when you mean "catch up with main."

```bash
# Push from the worktree — use HEAD:<branch> because the worktree branch
# tracks origin/main (see the gotcha above), not its own remote ref.
git push -u origin HEAD:<branch>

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
