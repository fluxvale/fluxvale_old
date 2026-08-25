# fluxvale-fhb.2 — K8s exec file-ops client

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.1`

## Goal
Build a new module under `apps/platform/lib/flux_vale/clients/k8s/` that performs file operations against an app pod via `kubectl exec` (or Kubereq's exec capability): `ls`/stat, stream-upload, stream-download, mkdir, rename, delete.

## Context
Second sub-task of the Web File Manager epic. The exec client is the low-level mechanism; `.3` wraps it in an Ash domain + JSON:API surface. This module is the bridge between "platform wants to touch a pod's files" and "the pod's container actually executes the file ops."

The app container already has the PVC mounted at `/data` (per the deployer's hardcoded mount path), so exec-ing into it gives direct filesystem access to the user's data.

## Decisions
- **Streaming, not base64-in-memory.** Upload/download must stream binary to avoid OOM on large files. Options: pipe through `tar` over exec stdin/stdout, or chunked base64 with bounded memory. Decide based on Kubereq's exec streaming support.
- **Pod discovery:** resolve the running pod name from the Deployment (label selector `fluxvale.io/app-id`) before exec-ing — don't assume a fixed pod name.
- **Error surface:** map exec exit codes / stderr to typed errors (`{:error, :not_found}`, `{:error, :permission_denied}`, etc.) so `.3` can render them as JSON:API errors.

## Scope
- New module `FluxVale.Clients.K8s.FileOps` (or similar)
- Operations: `list(path)`, `stat(path)`, `upload(path, stream)`, `download(path)`, `mkdir(path)`, `rename(from, to)`, `delete(path)`
- Unit tests against a real pod on local kind (round-trip checksum verification)

## Validation
- Round-trip: upload a binary file, download it, checksums match
- `list` on an empty dir returns `[]`; on a nested dir returns entries with size/mtime
- `delete` on a missing path returns `{:error, :not_found}`

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `fluxvale-fhb.1` (RBAC)
- Blocks: `fluxvale-fhb.3` (Files API)
- Existing K8s clients: `apps/platform/lib/flux_vale/clients/k8s/resources/`
- Pod label selector: `fluxvale.io/app-id` (per `infra/kubernetes/templates/deployment.yaml`)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
