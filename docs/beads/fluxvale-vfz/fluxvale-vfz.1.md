# fluxvale-vfz.1 — Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** —

## Goal
Produce a decision doc evaluating three SFTP-gateway architectures and selecting one for implementation in `.2`.

## Context
First sub-task of the SFTP Gateway epic (`fluxvale-vfz`). The architecture choice gates all subsequent work — deployment shape, auth model, and credential provisioning all depend on it. This is a research/design task, not implementation.

## Decisions
Evaluate three candidates against these criteria: multi-tenancy isolation, storage-access compatibility (FluxVale uses RWO `local-path` PVCs, not RWX), auth-integration effort, per-pod resource overhead, operational complexity.

### Candidate A — per-pod SFTPGo sidecar
A second container in each app pod's Deployment, sharing the `data` volume mount, running [SFTPGo](https://github.com/sftpgo/sftpgo) (mature, Go, supports SFTP/FTP/WebDAV, has its own auth). Exposed via a second IngressRoute on port 22 (or a separate subdomain).
- **Pro:** Clean isolation (one SFTP instance per pod); standard K8s pattern; SFTPGo is battle-tested.
- **Con:** Resource overhead per pod; SFTPGo has its own user system (needs syncing with FluxVale identity); requires deployer changes for multi-container pods; SFTP on port 22 needs a dedicated IP or non-standard port per pod.

### Candidate B — shared SFTP gateway service
One SFTPGo (or similar) instance in the platform namespace, fronting all app PVCs. Requires either RWX storage (FluxVale uses RWO local-path) or a volume-attach/detach mechanism.
- **Pro:** Single service to operate; no per-pod overhead.
- **Con:** **Likely incompatible with current storage** (RWO local-path can't be mounted RWX across nodes); cross-namespace volume mounting is complex; single point of failure.

### Candidate C — exec-backed SFTP
An SFTP server that proxies to `kubectl exec` against the app pod (no real SFTP daemon in the pod). Implementable as a custom service or via a tool like [ssh-vault](https://github.com/ssh-vault/ssh-vault)-style shims.
- **Pro:** No changes to app pods; reuses the `pods/exec` RBAC from `fluxvale-fhb.1`; storage stays where it is.
- **Con:** Custom build (no off-the-shelf solution); exec overhead per operation; hardest to make robust.

## Scope
- Research each candidate (spike — read docs, maybe a proof-of-concept on local kind)
- Write decision doc at `docs/beads/fluxvale-vfz/fluxvale-vfz.1.md` (append to this file) with the chosen architecture + rationale
- Note any cross-epic dependencies (e.g. if Candidate C is chosen, hard-depend on `fluxvale-fhb.1`)

## Validation
- Decision doc committed with a clear recommendation + rationale + rejected alternatives
- If Candidate A or C, a local-kind proof-of-concept demonstrates SFTP login + file write to a pod's `/data`

## References
- Parent epic: `fluxvale-vfz`
- Companion web file manager epic: `fluxvale-fhb`
- PikaPods SFTP model (reference UX): https://docs.pikapods.com/manage/files
- SFTPGo: https://github.com/sftpgo/sftpgo
- Storage class (RWO local-path): `docs/beads/fluxvale-m71/fluxvale-m71.15.md:22`
- Blocks: `fluxvale-vfz.2` (deployment)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
