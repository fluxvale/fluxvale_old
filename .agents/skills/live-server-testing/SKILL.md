---
name: live-server-testing
description: Safety-first workflow for testing infrastructure changes against live servers. Covers check mode limitations, session management, rollback procedures, and validation commands.
when_to_use: Activate when the user wants to test Ansible/Terraform/K8s changes against a production or staging server, or when running any infra tool that could affect remote access.
---

# Live Server Testing Workflow

This skill enforces a safety-first approach when testing infrastructure changes against real, live servers. The goal is simple: **never lose access to a server because of a change you made.**

## When to Use

Activate this skill whenever:
- Running Ansible playbooks against a remote server
- Applying Terraform/OpenTofu changes to cloud infrastructure
- Applying K8s manifests that could affect networking or ingress
- Modifying SSH, firewall, or network configuration on a remote host
- The user says "test this on the server" or "run it against the real server"

## Mandatory Permission Gate

**You MUST ask for explicit user permission before executing any command that modifies a live server.**

This is a hard rule. Even if the change is "obviously correct" or "just a package install," you must ask first. The user may have constraints you are unaware of (maintenance windows, other pending changes, observability concerns, change-control policies).

### What Requires Permission
- Running Ansible playbooks **without `--check`** against a remote host
- `tofu apply` or any infrastructure-as-code apply operation
- `kubectl apply`, `helm install/upgrade` against a non-local cluster
- Any SSH command that modifies files, installs software, or restarts services
- Any database migration or schema change on a remote database

### What Does NOT Require Permission (dry-run / read-only)
- `ansible-playbook --check`, `tofu plan`, `kubectl --dry-run`
- `kubectl get`, `ssh ... cat`, `systemctl status`
- Local-only execution (kind cluster, local Docker, localhost)

### Permission Protocol

Before executing live, you must:

1. **Load this skill** (`live-server-testing`) if it is not already active.
2. **Present a clear summary** of what will change:
   - Which server(s) are affected
   - What commands will run
   - What the expected outcome is
   - What the rollback plan is
3. **Ask explicitly:** "Do I have permission to execute these changes on the live server?"
4. **Wait for explicit confirmation.** Do not proceed on assumptions, implied consent, or "go ahead" in a different context.
5. **If denied or unclear:** Stick to dry-run only and report the results.

## The Golden Rule

**Always maintain a backup path to the server.**

If you have only one way in (one SSH session, one IP, one key), and your change breaks it, you're locked out. Every test must have a recovery plan.

## Pre-Test Checklist

Before running any change against a live server:

- [ ] **Existing session open:** You have an active SSH/console session to the server
- [ ] **Key access verified:** Password auth is not your only access method
- [ ] **Backups exist:** Config files are backed up (Ansible's `backup: true`, Terraform state, etc.)
- [ ] **Change is scoped:** You're using `--limit`, `--target`, or equivalent to limit blast radius
- [ ] **Dry-run done:** Check mode/plan mode executed first (with known limitations)

## Step 0: Verify Access Matches Current Infra State

**The Pre-Test Checklist above assumes access is working. This step verifies that assumption.** Infra changes (port relocations, key rotations, firewall rule changes) silently invalidate documented access paths. Don't trust this skill's own examples or older task docs to be current — verify against the source of truth before attempting a connection.

### 0a: Find the current access parameters

For each server you're about to touch, check the **source of truth** for the current SSH port, IP, user, and key:

- **FluxVale Netcup server (`nuremberg-01`):** see root `AGENTS.md` "Netcup SSH access (post-vfz.8)" section. The source of truth for the port is `infra/ansible/roles/ssh/defaults/main.yml:ssh_port`; for fail2ban, `infra/ansible/roles/fail2ban/defaults/main.yml:fail2ban_ssh_port`; for the UFW whitelist, `infra/ansible/roles/ufw/defaults/main.yml`.
- **Recent task docs in `docs/archive/beads/fluxvale-vfz/`** (and similar live-infra epics — archived pre-GitHub-migration records) for port/key relocations that may have landed since this skill was last updated.
- **`infra/ansible/inventory.yml`** (gitignored; on your local machine) for `ansible_port` / `ansible_host` / `ansible_user`.

If the skill's examples disagree with the source of truth, **the source of truth wins.** Update the skill in the same PR if you discover drift.

### 0b: Bootstrap the host key BEFORE attempting auth

If this is the first connection from a new machine (or the host key changed), `ssh-keyscan` the host into `~/.ssh/known_hosts` first. **Do NOT use `BatchMode=yes` for a first-time connection** — its `Host key verification failed` failure is indistinguishable from an auth failure from fail2ban's perspective, and counts toward brute-force limits. Concrete case (2026-07-22): three `BatchMode=yes` failures tripped fail2ban's `maxretry=3` → 1h IP block on port 22222.

```bash
# Bootstrap (safe — read-only key fetch)
ssh-keyscan -p <port> <host> >> ~/.ssh/known_hosts
# Then attempt auth
ssh -p <port> <user>@<host>
```

### 0c: Verify a fresh connection works before relying on it

Open a NEW terminal (not the one driving the test) and connect. This confirms the post-bootstrap state works; don't discover a stale keychain or wrong port only after your main session's change has half-landed.

## Step 1: Dry-Run / Check Mode

Always start with a dry-run, but understand its limitations.

### Ansible
```bash
ansible-playbook -i inventory.yml playbooks/bootstrap.yml --limit <region> --check
```

**Known limitations:**
- `package` module may fail with "python3-apt must be installed" — it auto-installs in normal mode
- `service` module may report changes that won't actually happen
- Handlers don't run in check mode
- Tasks with `when: result is changed` may behave differently

**Do not treat check mode as a guarantee.** It's a smoke test, not proof.

### Terraform / OpenTofu
```bash
tofu plan
```

Review the plan carefully. Look for changes to:
- SSH access (security groups, firewall rules)
- Network interfaces
- State that could cause recreation

### Kubectl
```bash
kubectl apply --dry-run=client -f manifest.yaml
kubectl diff -f manifest.yaml
```

`--dry-run=server` is more accurate but still not 100%.

## Step 2: Execute the Change

Run the actual change, but keep your existing session open.

```bash
ansible-playbook -i inventory.yml playbooks/bootstrap.yml --limit <region>
```

**Watch for:**
- Tasks that restart services (sshd, networking, firewall)
- Tasks with `validate:` directives — if they fail, the change was blocked
- Failed tasks that left the system in a half-applied state

## Step 3: Validation — The Critical Step

**Do not skip this.** Many outages happen because someone ran a playbook, saw "ok=3 changed=2", and walked away.

### 3a: Verify the intended change worked
```bash
# For SSH changes:
ssh root@<server-ip> "grep PasswordAuthentication /etc/ssh/sshd_config"

# For package installations:
ssh root@<server-ip> "systemctl status <service>"

# For firewall changes:
ssh root@<server-ip> "ufw status"
```

### 3b: Verify you still have access
**Open a NEW terminal/window** and connect:
```bash
ssh root@<server-ip>
```

**Why a new terminal?** Your existing session may still work because it was established before the change. A new connection tests the post-change state.

### 3c: Verify no unintended side effects
```bash
# Check services are still running
ssh root@<server-ip> "systemctl --failed"

# Check disk space (logs from failed tasks can fill disks)
ssh root@<server-ip> "df -h"

# Check for backup files left behind
ssh root@<server-ip> "ls -la /etc/ssh/sshd_config*"
```

## Step 4: Cleanup

After successful validation:

- [ ] Close the NEW terminal (confirms the connection was real)
- [ ] Keep the ORIGINAL session open until you're 100% confident
- [ ] Clean up backup files if desired:
  ```bash
  ssh root@<server-ip> "rm -f /etc/ssh/sshd_config.*~"
  ```

## Code Fixes Discovered During Validation

During E2E validation or live debugging, you will often discover bugs that block progress. The urgency of the debugging loop creates pressure to merge fix PRs quickly. **Resist this pressure.** The merge approval gate applies equally during debugging.

### The Rule

Every PR — including emergency fixes discovered during validation — requires **explicit engineer approval** before merging. The approval standard (what counts, what doesn't, per-PR non-carryover, why debugging urgency is not approval) is canonical in **`branch-hygiene` Rule 2**; the points below are the validation-context restatements.

### The Workflow

When you discover a bug during validation:

1. **Fix the code** — implement the fix, run quality gates locally
2. **Push the PR** — commit, push, wait for CI
3. **STOP.** Present the PR:
   > "Discovered a bug during E2E validation: [description]. Fix is ready at PR #XXX, CI green. This is blocking the validation — may I merge it?"
4. **Wait for explicit approval** ("merge it", "go ahead", "approved")
5. Only then merge and continue debugging

### What Does NOT Count as Merge Approval

Permission to test on the live server; a previous approval for a different PR; the urgency of the debugging loop; CI passing; the fix being "obviously correct" or a one-line change. (Full list: `branch-hygiene` Rule 2.)

### Why This Matters

The engineer may have constraints you are unaware of:
- Other pending changes on `main` that could conflict
- Review requirements for compliance/audit trails
- Intentional freeze windows
- Desire to review the fix before it hits production

A 30-second question prevents a policy violation.

## Emergency Rollback

If you lose access:

### Scenario: SSH locked out
1. **Use your cloud provider's console** (VNC, serial console, rescue mode)
2. **Mount the disk** and edit `/etc/ssh/sshd_config` directly
3. **Restart sshd** from the console
4. **Never happened?** Add a second key or a secondary access method before the next change

### Scenario: Firewall blocked everything
1. **Cloud provider console** → disable firewall/reset security groups
2. **Or rescue mode** → disable UFW/iptables from chroot

### Scenario: Ansible left system in broken state
1. **Rescue mode** or console access
2. **Restore from backups** if available
3. **Or manually undo** the specific changes

## Risk Matrix

| Change Type | Risk Level | Required Safety |
|---|---|---|
| Adding a monitoring exporter | Low | Check mode + status check |
| Installing packages | Low-Medium | Check mode + service status |
| SSH hardening | **High** | Check mode + NEW session test + backup session |
| Firewall rules | **High** | Check mode + NEW session test + console access ready |
| Network config | **Critical** | Check mode + NEW session test + console access + off-hours |
| K8s ingress changes | Medium | Dry-run + diff + test endpoint |

## Anti-Patterns (Never Do These)

- ❌ Run a playbook against all servers at once (`--limit all` for untested changes)
- ❌ Close your only SSH session before testing a new connection
- ❌ Run without `--limit` on the first test
- ❌ Skip validation because "it worked last time"
- ❌ Apply changes during peak hours without a maintenance window
- ❌ Merge a fix PR discovered during validation without explicit engineer approval (even if it's blocking progress — see "Code Fixes Discovered During Validation" above)

## One-Line Usage

```
Test the SSH hardening role on the nuremberg server
```

The skill will enforce: dry-run → execute with open session → validate with new connection → cleanup.
