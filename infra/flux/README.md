# FluxCD Bootstrap Configuration
#
# FluxCD is installed and bootstrapped via Ansible in staging/production clusters.
# See: `infra/ansible/roles/fluxcd/`
#
# IMPORTANT: FluxCD is NOT installed in local development.
# The local kind cluster only runs customer app pods.
# The control plane runs natively via `make dev`.
#
# Bootstrap is performed automatically by the `fluxcd` Ansible role after
# installing the FluxCD controllers. The role runs:
#
#   flux bootstrap git \
#     --url=ssh://git@github.com/fluxvale/fluxvale.git \
#     --branch=main \
#     --path=infra/flux \
#     --components=source-controller,kustomize-controller,helm-controller,notification-controller \
#     --private-key-file=/root/.ssh/fluxcd-deploy-key \
#     --silent
#
# Components included:
# - source-controller: Fetches Git repositories and Helm charts
# - kustomize-controller: Applies Kustomize overlays
# - helm-controller: Manages Helm releases
# - notification-controller: Handles notifications and webhooks
#
# Excluded from this task (handled by CI/GitHub Actions in m71.16):
# - image-reflector-controller: Scans image registries for new tags
# - image-automation-controller: Updates Git repo with new image tags
#
# After bootstrap, the operator must manually add the generated SSH deploy key
# to the GitHub repository (Settings → Deploy keys → Add deploy key).
# FluxCD will then watch the `infra/flux/` directory and automatically apply
# any changes committed to the `main` branch.
#
# To verify FluxCD is running:
#   flux check
#
# To see the Kustomization status:
#   flux get kustomizations
#
# To see the GitRepository status:
#   flux get sources git
#
# See: https://fluxcd.io/flux/installation/bootstrap/gitHub/
