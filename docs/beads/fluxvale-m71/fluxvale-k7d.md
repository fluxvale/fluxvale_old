# Task 2.1: Base System Setup

**Beads ID:** `fluxvale-k7d`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Hardened Debian 13 server ready for k3s installation.

## Ansible Roles

### `base`

- [ ] System update (`apt update && apt upgrade`)
- [ ] Install base packages: `curl`, `wget`, `git`, `htop`, `jq`, `yq`, `nfs-common`, `socat`, `conntrack`, `ebtables`, `ethtool` (k3s prerequisites)
- [ ] Disable swap (required for k3s: `swapoff -a`, remove swap from `/etc/fstab`)
- [ ] Load required kernel modules: `br_netfilter`, `overlay`, `nf_conntrack`
- [ ] Set sysctl params: `net.bridge.bridge-nf-call-iptables=1`, `net.ipv4.ip_forward=1`
- [ ] Configure timezone to UTC
- [ ] Set hostname to `fluxvale-prod-1` (or configurable)
- [ ] SSH hardening:
  - [ ] Disable password authentication (`PasswordAuthentication no`)
  - [ ] Disable root password login (key-only, already done manually)
  - [ ] Set `PermitRootLogin prohibit-password`
  - [ ] Disable `ChallengeResponseAuthentication`
- [ ] Install and configure fail2ban (ban after 5 failed SSH attempts)

### `firewall`

- [ ] Install UFW
- [ ] Default deny incoming, allow outgoing
- [ ] Allow SSH (port 22)
- [ ] Allow HTTP (port 80)
- [ ] Allow HTTPS (port 443)
- [ ] Allow staging HTTP (port 8080)
- [ ] Allow staging HTTPS (port 8443)
- [ ] Allow k3s API ports (6443, 6444, 6445) — localhost only
- [ ] Enable firewall

## Acceptance Criteria

- [ ] `ssh root@<server>` works with key auth only
- [ ] `ufw status` shows correct rules
- [ ] `fail2ban-client status sshd` shows active jail
- [ ] `swap` command shows no active swap
