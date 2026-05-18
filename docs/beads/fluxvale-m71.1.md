# beads Task: m71.1 — k3s Prerequisites

## Goal
Create an Ansible role (`infra/ansible/roles/k3s_prereqs/`) that prepares a Debian server for k3s installation by disabling swap, loading required kernel modules, and applying necessary sysctl settings.

## Context
This is Task 2.1b of the Server Provisioning epic (m71). It follows SSH hardening (m71.4) and precedes k3s installation (m71.5). These are standard prerequisites documented by both k3s and Kubernetes upstream.

Key consideration: k3s will fail to start if swap is enabled or if the `br_netfilter` and `overlay` modules are missing. The sysctl settings are required for pod networking to function correctly.

## Decisions

- **Separate role**: Despite the original plan having a `common` role, we split UFW (m71.2), fail2ban (m71.3), and k3s prereqs into separate roles for better composability and reviewability.
- **Kernel modules**: Load `overlay` and `br_netfilter` persistently via `/etc/modules-load.d/` so they survive reboots.
- **Sysctl persistence**: Write settings to `/etc/sysctl.d/99-k8s.conf` and reload with `sysctl --system`.
- **Swap disable**: Use `ansible.posix.mount` to remove swap from `/etc/fstab`, then use `ansible.builtin.command` to run `swapoff -a`.
- **Idempotency**: All tasks are idempotent — modules use `lineinfile` or copy to specific files, swapoff is guarded by a check, sysctl uses the `sysctl` module.

## References
- Parent epic: `fluxvale-m71`
- Precedes: `fluxvale-m71.5` (k3s single-node server)
- Related tasks: `fluxvale-m71.2` (UFW), `fluxvale-m71.3` (fail2ban), `fluxvale-m71.4` (SSH hardening)
- Upstream docs: https://docs.k3s.io/installation/requirements, https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/#before-you-begin

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-18
- **Merged via:** PR #36
- **Outcome:** Created the `k3s_prereqs` Ansible role with idempotent tasks for swap disable, kernel module loading (`overlay`, `br_netfilter`), and sysctl settings for Kubernetes networking. Verified live on Netcup server (159.195.151.119) — all checks passed.
