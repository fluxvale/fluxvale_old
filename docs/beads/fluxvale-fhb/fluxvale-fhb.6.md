# fluxvale-fhb.6 — Web: upload UX (drag-drop multi-file + chunked/resumable uploads)

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.3`

## Goal
Add the upload flow to the file browser: drag-drop multi-file, per-file progress bar, chunked/resumable uploads for reliability on larger files. The hard part of the frontend — kept separate from `.5` because chunking has distinct protocol concerns.

## Context
Sixth sub-task of the Web File Manager epic. This is what makes the file manager usable for the actual Kavita use case (uploading a comic/ebook library). Without chunked/resumable uploads, browser uploads of multi-GB libraries fail on flaky connections and there's no way to resume.

## Decisions
- **Chunking protocol: TBD in this task.** Evaluate `tus` (resumable upload protocol, has JS + server libs) vs custom chunking (simpler, but reinvents resume logic). The task owner decides based on: reliability gains, server-side complexity (does the Files API `.3` need a chunk-assembly endpoint?), and library maturity.
- **Per-file progress:** real progress (bytes uploaded), not a spinner.
- **Concurrency:** upload N files in parallel (bounded, e.g. 3 concurrent) to avoid saturating the connection.
- **Folder upload:** support if the browser supports `<input type="file" webkitdirectory>` — nice-to-have, not required for MVP.

## Scope
- Drag-drop zone on the file browser
- Multi-file upload with per-file progress
- Chunked/resumable uploads (protocol decision in-task)
- Concurrent upload limiting
- Playwright E2E + a slow-network simulation

## Validation
- Upload a 100 MB file on a throttled connection succeeds
- Interrupted upload (kill tab mid-upload, reopen) resumes
- Concurrent uploads don't corrupt each other
- Failed chunk retries

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `fluxvale-fhb.3` (Files API)
- Blocks: `fluxvale-fhb.7` (closeout)
- tus protocol: https://tus.io/
- May require API changes in `.3` if chunk-assembly endpoint is needed — flag back to `.3` owner if so

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
