# beads Task: m71.4 — SSH Hardening

## Goal
Create an Ansible role (`infra/ansible/roles/ssh/`) that hardens SSH on fresh Debian 13 servers before k3s installation.

## Context
This is Task 2.1a of the Server Provisioning epic (m71). SSH hardening is a foundational security step. It must be applied before k3s installation because Ansible relies on SSH to manage the server throughout the bootstrap process.

Key consideration: we must not lock ourselves out. The inventory already uses key-based auth with `ansible_user: root` and a specific SSH key file. We will disable password auth and root password login, but keep root key-based access since that's how Ansible connects.

## Decisions

- **Root key-based auth stays enabled**: Ansible connects as root with a key. Disabling root login entirely would break automation. We disable root *password* login only.
- **Secure ciphers/MACs**: Use Mozilla's modern OpenSSH recommendations (as of 2024).
- **Port 22**: Keep default SSH port. The UFW role (m71.2) will restrict access.
- **Role name**: `ssh` (not `sshd`) to match common Ansible conventions.

## References
- Parent epic: `fluxvale-m71`
- Blocks: `fluxvale-m71.5` (k3s single-node server)
- Related tasks: `fluxvale-m71.2` (UFW), `fluxvale-m71.3` (fail2ban)
