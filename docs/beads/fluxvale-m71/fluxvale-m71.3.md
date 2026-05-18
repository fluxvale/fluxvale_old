# beads Task: m71.3 — fail2ban

## Goal
Create an Ansible role (`infra/ansible/roles/fail2ban/`) that configures fail2ban for SSH brute-force protection.

## Context
This is Task 2.1d of the Server Provisioning epic (m71). It follows SSH hardening (m71.4), k3s prerequisites (m71.1), and UFW firewall (m71.2). It precedes k3s installation (m71.5).

Key considerations:
- fail2ban must integrate cleanly with the existing UFW and SSH hardening (m71.2/m71.4) already deployed on the Netcup server.
- The SSH jail must use reasonable defaults: 3 failed attempts within 10 minutes = 1-hour ban.
- fail2ban should monitor `/var/log/auth.log` (Debian default for SSH logging).
- The role must be idempotent and safe to run multiple times.

## Decisions

- **Separate role**: Following the pattern established by m71.1, m71.2, and m71.4, fail2ban is its own role for composability.
- **SSH jail only**: Scope is limited to SSH brute-force protection. Additional jails (e.g., HTTP) are post-launch.
- **Backend**: Use `systemd` journal backend if available (Debian 12+), fallback to `polling` for file-based monitoring.
- **Ban action**: Use the stock `iptables-multiport` action (already available on Debian), which integrates cleanly with UFW.
- **Defaults**:
  - `maxretry`: 3 (matches `ssh_max_auth_tries` in the ssh role)
  - `findtime`: 600 seconds (10 minutes)
  - `bantime`: 3600 seconds (1 hour)
  - `backend`: systemd (Debian 12 default for journal)
- **Configuration**: Use `jail.local` (not `jail.conf`) to avoid overwriting distro defaults and to keep upgrades safe.
- **Service**: Ensure fail2ban service is enabled and started after configuration.

## References
- Parent epic: `fluxvale-m71`
- Precedes: `fluxvale-m71.5` (k3s single-node server)
- Related tasks: `fluxvale-m71.1` (k3s prerequisites), `fluxvale-m71.2` (UFW), `fluxvale-m71.4` (SSH hardening)
- fail2ban docs: https://www.fail2ban.org/wiki/index.php/Main_Page
- Debian fail2ban package: https://packages.debian.org/bookworm/fail2ban

## Validation

- **ansible-lint**: Passed with 0 failures, 0 warnings (production profile)
- **Role structure**: Follows the same pattern as `ufw`, `ssh`, and `k3s_prereqs` roles
- **Idempotency**: Role uses `ansible.builtin.template` and `ansible.builtin.service` which are inherently idempotent
- **Integration**: Role added to `bootstrap.yml` playbook in the correct sequence (after `ufw`, before `k3s`)
- **Manual verification steps** (to be performed on target server):
  1. `systemctl status fail2ban` — service should be active and enabled
  2. `fail2ban-client status sshd` — SSH jail should be active
  3. `cat /etc/fail2ban/jail.local` — should show the configured values

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-18
- **Implemented at:** 2026-05-18
- **Closed at:** 2026-05-18
- **Branch:** `m71.3-fail2ban-role`
- **Merged via:** PR #39
- **Outcome:** Ansible role created with fail2ban package installation, `jail.local` configuration for SSH jail, and service management. Integrated into `bootstrap.yml` playbook. Live-tested on Netcup server (159.195.151.119) — fail2ban service active, SSH jail monitoring systemd journal.
