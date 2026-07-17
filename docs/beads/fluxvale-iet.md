# beads Task: iet — extend infra lint-k8s to cover infra/flux/** and non-template manifests

## Goal
Extend the CI `lint-k8s` job so committed K8s manifests under `infra/flux/**` and `infra/kubernetes/**` (not just `infra/kubernetes/templates/`) get automated validation.

## Context
PR #282 shipped new SFTPGo gateway manifests under `infra/flux/base/sftpgo-gateway/` that received zero CI lint (the lint-k8s job only globbed `infra/kubernetes/templates/*.yaml`); they were validated only by manual `kubectl dry-run`. These are real manifests (no `{{PLACEHOLDER}}` syntax) that ship to staging via Flux.

## Decisions
- **Two checks:** (1) `yq` YAML-syntax on every `.yaml` under `infra/flux` + `infra/kubernetes` (incl. templates — placeholders parse as strings); (2) `kubectl kustomize` build on every `kustomization.yaml` root under those trees (validates kustomize structure + rendered YAML; no cluster/CRDs needed).
- **Why not kubeconform:** would need Traefik + cert-manager CRD schemas — more brittle. kustomize-build catches the structural class of errors (bad kustomization, missing files, unrenderable YAML) at near-zero setup cost. Schema validation can be added later if a schema bug slips through.
- **kubectl via mise:** add `jdx/mise-action@v2` to the job (mise.toml already pins kubectl 1.31.0); `kubectl kustomize` is built in.
- Verified all 8 existing kustomization roots build clean today, so this introduces no red CI.
- Planning waived: user directed immediate work on the retro follow-ups.

## Validation
- `find infra/flux infra/kubernetes -name '*.yaml'` → all pass `yq eval`.
- Every `kustomization.yaml` under infra/flux + infra/kubernetes → `kubectl kustomize` succeeds.
- A deliberately malformed manifest under infra/flux/ would fail the job.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-16
- **Closed at:** 2026-07-16
- **Merged via:** PR #290
- **Outcome:** Extended lint-k8s to yq-syntax-check all manifests under infra/flux + infra/kubernetes and `kubectl kustomize`-build every kustomization root; added `.github/workflows/infra-ci.yml` to the infra-k8s paths-filter so lint-job changes self-trigger.
