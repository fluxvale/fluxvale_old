# Consolidate FluxCD ImageUpdateAutomation to Single Commit

**Goal:** Reduce FluxCD automated commits from 2 per deployment cycle to 1 by merging two separate `ImageUpdateAutomation` resources into one.

**Context:** FluxCD image automation currently runs two `ImageUpdateAutomation` resources (`fluxvale-staging` and `fluxvale-production`), each independently checking out `main`, updating setter markers, and committing. This produces up to 2 commits per deployment cycle — one for staging overlay and one for production overlay.

**Decisions:**
- Merged into a single `ImageUpdateAutomation` named `fluxvale` targeting `./infra/flux` (parent path)
- The `Setters` strategy scans recursively for `{"$imagepolicy": ...}` markers, so it finds markers in both `staging/kustomization.yaml` and `production/kustomization.yaml` and bundles all changes into one commit
- Kept the 5-minute interval from the original automations
- Updated commit message from "Automated image update for staging/production" to "Automated image update"

**Reference:**
- `infra/flux/image-automation/image-update-automation.yaml` — new consolidated resource
- `infra/flux/image-automation/kustomization.yaml` — updated resource list
- Related: `fluxvale-leo` (original image automation implementation)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-08
- **Merged via:** PR #125
- **Outcome:** Consolidated two ImageUpdateAutomation resources into one, reducing automated commits from 2 to 1 per deployment cycle
