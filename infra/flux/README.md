# FluxCD Bootstrap Configuration
#
# FluxCD is installed and bootstrapped via Ansible in staging/production clusters.
# See: `infra/ansible/roles/fluxcd/`
#
# IMPORTANT: FluxCD is NOT installed in local development.
# The local kind cluster only runs customer app pods.
# The control plane runs natively via `make dev`.
#
# ------------------------------------------------------------------------------
# Bootstrap Command
# ------------------------------------------------------------------------------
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
# ------------------------------------------------------------------------------
# Deploy Key Management (Manual)
# ------------------------------------------------------------------------------
#
# We use `flux bootstrap git` (NOT `flux bootstrap github`) to avoid storing
# a GitHub PAT in the Ansible repository or cluster. This is a deliberate
# security choice: no GitHub tokens are ever stored in our infrastructure code.
#
# Trade-off: the operator must manually add the SSH deploy key to GitHub.
#
# After the Ansible playbook runs, it prints the generated SSH public key.
# You must copy this key and add it to the GitHub repository:
#
#   1. Go to https://github.com/fluxvale/fluxvale/settings/keys
#   2. Click "Add deploy key"
#   3. Paste the public key printed by Ansible
#   4. Leave "Allow write access" UNCHECKED (read-only is sufficient for manifest sync)
#   5. Click "Add key"
#
# Why manual? Because `flux bootstrap github` would require a GitHub PAT
# with `admin:public_key` scope. We prefer not to store that token in our
# Ansible inventory or anywhere in the repository.
#
# ------------------------------------------------------------------------------
# Multi-Cluster Deploy Key Strategy
# ------------------------------------------------------------------------------
#
# Each cluster generates its OWN unique SSH key pair during bootstrap.
# This is the recommended approach for security isolation.
#
# - One deploy key per cluster on GitHub
# - GitHub allows up to 100 deploy keys per repository
# - If a cluster is compromised, revoke only that cluster's key
# - If you migrate/rebuild a cluster, generate a new key and update GitHub
#
# Example with 3 clusters (v5n / multi-region):
#
#   Cluster        Deploy Key Name (suggested)           GitHub Key
#   ----------------------------------------------------------------
#   netcup-prod    fluxcd-netcup-prod                    AAAAB3NzaC1...
#   netcup-staging fluxcd-netcup-staging                 AAAAB3NzaC1...
#   do-nyc1        fluxcd-do-nyc1                        AAAAB3NzaC1...
#
# ------------------------------------------------------------------------------
# Post-Bootstrap Verification
# ------------------------------------------------------------------------------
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
# See: https://fluxcd.io/flux/installation/bootstrap/git/
