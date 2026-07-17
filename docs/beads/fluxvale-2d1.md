# beads Task: 2d1 — worktree-workflow first-push refspec note

## Goal
Add a note to `.agents/skills/worktree-workflow/SKILL.md` Step 4 so the first push from a worktree doesn't target `main`.

## Context
Recurring across two sessions (syz/PR #285 and vfz.7/PR #282): `git worktree add ../x -b branch origin/main` sets the new branch's upstream to `origin/main`, so `git push` / `git push -u origin <branch>` is rejected (`-> main, non-fast-forward`). Fixed on the fly each time with `git push -u origin HEAD:<branch>`.

## Decisions
- Fix the documented command in Step 4 to use the explicit refspec `git push -u origin HEAD:<branch>` (works regardless of upstream), plus a one-paragraph explanation.
- Planning waived: user directed immediate work on the retro follow-ups.

## Validation
- SKILL.md renders cleanly.
- Next worktree first-push follows the documented command without targeting main.

## Completion
- **Status:** In Progress
- **Claimed at:** 2026-07-16
