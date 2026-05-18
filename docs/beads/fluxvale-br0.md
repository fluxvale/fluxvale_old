# beads Task: br0 — Create ansible-provisioning and live-server-testing agent skills

## Goal
Create two new agent skills that codify the workflows we discovered during server provisioning work:
1. `ansible-provisioning` — End-to-end Ansible server provisioning workflow
2. `live-server-testing` — Safety-first testing against real servers

## Context
During work on `fluxvale-m71.4` (SSH hardening) and `fluxvale-rkf` (deployment fixes), we discovered several critical patterns that should be encoded as reusable skills so future engineers don't relearn them:

- Inventory must be copied from example, never hardcoded in repo
- SSH key access MUST be verified before running hardening playbooks
- Check mode has limitations (python3-apt, handlers, etc.)
- Always test a NEW SSH connection after changes that affect sshd
- Maintain backup sessions and have rollback plans

## Decisions

- **Two separate skills instead of one:**
  - `ansible-provisioning` is about the happy path (setup → execute → validate)
  - `live-server-testing` is about safety (dry-run → execute → validate with new session → rollback)
  - Engineers may need one without the other

- **Skills reference each other:**
  - `ansible-provisioning` mentions `live-server-testing` for high-risk changes
  - `live-server-testing` uses SSH hardening as its primary example

- **Updated AGENTS.md skills table:** Added all skills including the new ones

## References
- Related work: `fluxvale-m71.4`, `fluxvale-rkf`
- Related skills: `quality-gate`, `branch-hygiene`, `pr-approval`
