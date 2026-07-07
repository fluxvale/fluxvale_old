# fluxvale-fhb.7 — Closeout: E2E + staging verification vs Kavita's PVC + docs

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.4`, `.5`, `.6`

## Goal
Validate the full file-manager flow end-to-end on staging against a real app's PVC (Kavita), and publish user-facing + internal docs.

## Context
Final sub-task of the Web File Manager epic. The frontend (`.4`–`.6`) and backend (`.1`–`.3`) are merged; this task proves they work together against a real-world app and closes the epic.

Kavita is the test target because it's the app that motivated the epic (scan-based, needs files in `/data`). If the web file manager can populate a Kavita library without SFTP, the epic's goal is met.

## Decisions
- **Test target: Kavita** (already seeded in the catalog). Deploy a fresh instance, upload via the web file manager, scan, verify.
- **Docs:** user-facing help article (how to use the file manager) + AGENTS.md note on the Files domain + this epic's validation block filled in.

## Scope
- Deploy Kavita on staging
- Upload a real ebook/comic library (a few GB) via the web file manager
- Trigger a Kavita library scan
- Verify the media appears and is readable in Kavita's reader
- Write user-facing docs
- Update AGENTS.md

## Validation
- Kavita-on-FluxVale flow works end-to-end without SFTP
- Library scan picks up the uploaded files
- Reader can open a file
- Docs published

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `.4`, `.5`, `.6` (full frontend)
- Kavita seed: `fluxvale-br3`
- Kavita library scan docs: https://wiki.kavitareader.com/guides/scanner/

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
