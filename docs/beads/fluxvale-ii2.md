# beads Task: ii2 — Add Ansible linting to infra CI workflow

## Goal
Add `ansible-lint` checks to the GitHub Actions CI so that changes to `infra/ansible/**` are validated automatically.

## Context
The `infra-ci.yml` workflow already runs linting for OpenTofu, Helm, and K8s templates, but Ansible roles and playbooks were not covered. We recently added an SSH hardening role (`m71.4`) and want to ensure all future Ansible changes pass linting before merging.

## Decisions

- **Added `ansible = "13.6.0"` to `mise.toml`**: This makes the `ansible` tool versioned alongside the rest of our infrastructure tooling.
- **Installed `ansible-lint` via pip in CI**: `ansible-lint` is a Python package that's not directly available in mise, so we install it via pip after mise sets up Python.
- **Path filter `infra-ansible`**: Triggers when `infra/ansible/**`, `infra-ci.yml`, or `mise.toml` changes.
- **Runs `ansible-lint roles/ playbooks/`**: Covers all roles and playbooks in the `infra/ansible/` directory.

## References
- Blocks: `fluxvale-m71.4` (SSH hardening — needs CI validation)
- Related: `fluxvale-m71` (Server Provisioning epic)
