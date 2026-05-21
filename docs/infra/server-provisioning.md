# Server Provisioning

This guide covers provisioning a bare Debian server into a k3s node using Ansible.

> **Agent skills:** For the automated workflow, see `.agents/skills/ansible-provisioning/` (inventory setup, SSH verification, playbook execution) and `.agents/skills/live-server-testing/` (safety checks for live server changes).

## Prerequisites

- A Debian server (e.g., Netcup RS 2000 G12)
- SSH root access with a key (password auth will be disabled during provisioning)
- `mise` installed locally

## Setup

### 1. Install tools

```bash
mise install
```

This installs `ansible-core`, `ansible-lint`, and all other infrastructure tools.

### 2. Create your inventory

```bash
cd infra/ansible
cp inventory.example.yml inventory.yml
```

Edit `inventory.yml` with your server's details:

```yaml
all:
  children:
    nuremberg:
      hosts:
        nuremberg-01:
          ansible_host: "159.195.151.119"
          ansible_user: root
      vars:
        region: nuremberg
        nuremberg_server_ip: "159.195.151.119"
```

**Note:** `inventory.yml` is gitignored. Each engineer maintains their own local copy.

### 3. Set up the Ansible Vault password

The playbook reads encrypted secrets from `group_vars/all/secrets.yml`. You need the vault password to decrypt it. Ask the project owner for the current password (via a secure channel), then create the local vault password file:

```bash
echo 'VAULT_PASSWORD_HERE' > ~/.ansible_vault_pass
chmod 600 ~/.ansible_vault_pass
```

Verify it works:

```bash
ansible-vault view group_vars/all/secrets.yml
```

For rotation procedures, see [`rotate-ansible-vault-password.md`](rotate-ansible-vault-password.md).

### 4. Verify connectivity

```bash
ansible -i inventory.yml nuremberg -m ping
```

### 5. Run the playbook

```bash
ansible-playbook -i inventory.yml playbooks/bootstrap.yml --limit nuremberg
```

## What the Playbook Does

The bootstrap playbook applies roles in sequence:

1. **`ssh`** — Hardens SSH:
   - Disables password authentication
   - Disables root password login (keeps key-based access)
   - Configures secure ciphers, MACs, and KEX algorithms
   - Reduces `MaxAuthTries` to 3

2. **`k3s` — Install k3s with `--cluster-init`**

3. **`namespaces` — Create K8s namespaces**
   - `fluxvale-staging` (with ResourceQuota)
   - `fluxvale-production`
   - `platform` (for Traefik, cert-manager, CloudNativePG)
   - `monitoring` (for Grafana Alloy)

4. **(Future roles)**
    - `fluxcd` — Bootstrap FluxCD
    - `platform` — Traefik, cert-manager, CloudNativePG

## Security Notes

- **SSH key access must work before running the playbook.** The SSH role disables password auth. If your key doesn't work, you'll lock yourself out.
- **The playbook backs up `sshd_config`** before making changes.
- **Config validation runs before restart.** If an invalid config is generated, Ansible fails before restarting sshd.
- **The vault password file (`~/.ansible_vault_pass`) is never committed.** It lives in your home directory with 600 permissions.

## Troubleshooting

### "Permission denied (publickey)"

Ensure your SSH key is added to the server before running the playbook:
```bash
ssh-copy-id -i ~/.ssh/your-key root@<server-ip>
```

### "Module failed: python3-apt must be installed"

The `package` module needs `python3-apt` in check mode. The module auto-installs it in normal mode. Run without `--check`.

### "The vault password file was not found"

You skipped step 3. Create `~/.ansible_vault_pass` with the correct password.

### Ansible-lint failures

Run linting locally before committing:
```bash
cd infra/ansible
ansible-lint roles/ playbooks/
```
