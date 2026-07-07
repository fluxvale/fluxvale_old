# fluxvale-fhb.5 — Web: file operations (download, delete, rename, mkdir)

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.3`

## Goal
Add non-upload write operations to the file browser (`.4`): download a file, delete (with confirm), rename, and mkdir.

## Context
Fifth sub-task of the Web File Manager epic. Builds on the read-only browser (`.4`) to add the standard file-management interactions. Kept separate from `.6` (upload UX) because upload involves a distinct chunking protocol and is the harder frontend problem.

## Decisions
- **Delete confirmation:** modal confirm per existing patterns; bulk-delete (multi-select) is a stretch goal, not required for MVP.
- **Download:** direct browser download via the Files API download endpoint (streamed response).
- **Inline rename:** rename via a modal or inline-edit on the row; decide based on consistency with other FluxVale UI patterns.
- **Optimistic updates:** invalidate the TanStack Query list on success; roll back on error.

## Scope
- Download, delete (with confirm), rename, mkdir actions on the file browser
- Consumes Files API write endpoints from `.3`
- Playwright E2E covering each op

## Validation
- Playwright: download triggers a browser download; delete confirm flow works; mkdir then navigate into it; rename then re-list shows new name
- Optimistic update rolls back on API error

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `fluxvale-fhb.3` (Files API), works on top of `fluxvale-fhb.4` (browser)
- Blocks: `fluxvale-fhb.7` (closeout)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
