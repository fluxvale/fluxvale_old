# beads Task: m71.2 — UFW Firewall

## Goal
Create an Ansible role (`infra/ansible/roles/ufw/`) that configures UFW firewall with default-deny incoming, allows ports 22/80/443, and applies rate limiting on the SSH port.

## Context
This is Task 2.1c of the Server Provisioning epic (m71). It follows SSH hardening (m71.4) and k3s prerequisites (m71.1), and precedes fail2ban (m71.3) and k3s installation (m71.5).

Key consideration: UFW must be configured before k3s and platform services are installed, because those services will bind to ports 80/443. The role must be idempotent and safe to run multiple times without breaking existing connections.

## Decisions

- **Separate role**: Split UFW into its own role (`ufw`) for composability, matching the pattern established by m71.1 and m71.4.
- **Default deny incoming, allow outgoing**: Standard secure firewall posture.
- **Rate limiting on SSH**: Use UFW's built-in `limit` rule for SSH (port 22) to mitigate brute-force attempts. This complements the fail2ban role (m71.3) which will provide additional SSH protection.
- **Idempotency**: Use the `community.general.ufw` module which is fully idempotent.
- **UFW enable**: Only enable after rules are applied, to prevent lockout.

## References
- Parent epic: `fluxvale-m71`
- Precedes: `fluxvale-m71.3` (fail2ban), `fluxvale-m71.5` (k3s single-node server)
- Related tasks: `fluxvale-m71.1` (k3s prerequisites), `fluxvale-m71.4` (SSH hardening)
- UFW docs: https://help.ubuntu.com/community/UFW

## Validation

Dry-run executed on live Netcup server (159.195.151.119) via `ansible-playbook --check` (expected failure on uninstalled UFW), followed by actual run.

Results:
- UFW installed and enabled successfully
- `ufw status verbose` shows:
  - Status: active
  - Default: deny (incoming), allow (outgoing), deny (routed)
  - 22/tcp LIMIT IN (rate limiting for SSH)
  - 80/tcp ALLOW IN (HTTP)
  - 443/tcp ALLOW IN (HTTPS)
  - IPv4 and IPv6 rules both present
- New SSH connection works after UFW activation
- `systemctl --failed` shows 0 failed services
- Raw iptables rules confirm rate limiting (`recent: UPDATE seconds: 30 hit_count: 6`)
- Idempotency verified by re-running the role — all tasks returned `ok` (no changes)
- Full `bootstrap.yml` playbook (ssh + k3s_prereqs + ufw) executed successfully on live server:
  - `ok=14, changed=0, failed=0` — all roles are idempotent and coexist cleanly

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-18
- **Merged via:** PR #37
- **Outcome:** Created `infra/ansible/roles/ufw/` with default-deny incoming, allow 22/80/443, SSH rate limiting. Role integrated into bootstrap playbook and validated live on Netcup server (159.195.151.119).
