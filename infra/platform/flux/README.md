# FluxCD Bootstrap Configuration
#
# FluxCD is installed via `flux bootstrap` command in staging/production clusters.
# This file documents the bootstrap command and expected components.
#
# IMPORTANT: FluxCD is NOT installed in local development.
# The local kind cluster only runs customer app pods.
# The control plane runs natively via `make dev`.
#
# Bootstrap command (run when setting up a staging/production cluster):
#
#   flux bootstrap git \
#     --url=ssh://git@github.com/FluxVale/fluxvale.git \
#     --branch=main \
#     --path=infra/platform/flux \
#     --components=source-controller,kustomize-controller,helm-controller,notification-controller,image-reflector-controller,image-automation-controller \
#     --private-key-file=<path-to-private-key>
#
# Components included:
# - source-controller: Fetches Git repositories and Helm charts
# - kustomize-controller: Applies Kustomize overlays
# - helm-controller: Manages Helm releases
# - notification-controller: Handles notifications and webhooks
# - image-reflector-controller: Scans image registries for new tags
# - image-automation-controller: Updates Git repo with new image tags
#
# After bootstrap, FluxCD will watch the infra/platform/flux/ directory
# and automatically apply any changes committed to the main branch.
#
# To verify FluxCD is running:
#   flux check
#
# To see the Kustomization status:
#   flux get kustomizations
#
# See: https://fluxcd.io/flux/installation/
