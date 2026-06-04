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

The playbook reads encrypted secrets from `group_vars/all/secrets.yml`. The vault password is fetched from Bitwarden Secrets Manager via `scripts/ansible-vault-pass.sh`.

**Add these to your shell profile** (`~/.bashrc`, `~/.zshrc`, etc.):

```bash
export BWS_ACCESS_TOKEN="ask-the-project-owner-for-this"
export ANSIBLE_VAULT_PASSWORD_FILE="$HOME/Work/FluxVale/fluxvale/infra/ansible/scripts/ansible-vault-pass.sh"
```

Verify it works:

```bash
cd infra/ansible
ansible-vault view group_vars/all/secrets.yml
```

For rotation and recovery procedures, see [`rotate-ansible-vault-password.md`](rotate-ansible-vault-password.md).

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

4. **`fluxcd` — Bootstrap FluxCD**

5. **`traefik` — Install Traefik via Helm**

6. **`traefik_routing` — Configure IngressRoutes**

7. **`fnox` — Install fnox and Bitwarden SM CLI**

8. **`cert_manager` — Install cert-manager**

9. **`cert_manager_issuers` — Configure Let's Encrypt issuers**

10. **`cloudnativepg` — Install PostgreSQL operator**

11. **`postgresql_clusters` — Create staging and production databases**
    - Creates CloudNativePG `Cluster` resources
    - Configures automated backups to Cloudflare R2
    - Creates `database-url` secrets for Phoenix
    - **Prerequisite:** R2 buckets and API tokens must be created manually (see below)

## Security Notes

- **SSH key access must work before running the playbook.** The SSH role disables password auth. If your key doesn't work, you'll lock yourself out.
- **The playbook backs up `sshd_config`** before making changes.
- **Config validation runs before restart.** If an invalid config is generated, Ansible fails before restarting sshd.
- **No local vault password file needed** — the vault password is fetched from Bitwarden SM at runtime via `scripts/ansible-vault-pass.sh`

## Prerequisites Before Running the Playbook

### Cloudflare R2 Buckets for PostgreSQL Backups

The `postgresql_clusters` role requires R2 buckets and API tokens to be created **manually** before running Ansible. Ansible cannot create R2 resources.

**1. Create R2 buckets (Cloudflare dashboard):**
   - `fluxvale-staging-backups`
   - `fluxvale-production-backups`

**2. Create API tokens (one per environment, scoped to specific buckets):**
   - Go to R2 → Account Details → Manage API Tokens
   - Create **Account API Token** with **Object Read & Write** permission
   - Scope each token to its respective bucket only
   - Save the **Access Key ID** and **Secret Access Key** immediately (you cannot retrieve the secret again)

**3. Save secrets in Bitwarden Secrets Manager:**

| Secret Name | Staging Value | Production Value |
|---|---|---|
| `r2-access-key-id` | Token Access Key ID | Token Access Key ID |
| `r2-secret-access-key` | Token Secret Key | Token Secret Key |
| `r2-account-id` | Your Cloudflare Account ID | Same |
| `r2-endpoint` | `https://<account-id>.r2.cloudflarestorage.com` | Same |
| `r2-bucket-name` | `fluxvale-staging-backups` | `fluxvale-production-backups` |

Add these to both the staging and production Bitwarden projects so `fnox` can retrieve them during bootstrap.

**R2 free tier:** 10 GB-month of storage is free. Platform PostgreSQL backups are expected to stay under 2 GB total for years, so we remain on the free tier indefinitely. Backups include daily base backups plus WAL archiving with a 14-day retention policy.

### Restore Procedures

See [`docs/infra/postgresql-restore.md`](./postgresql-restore.md) for:
- Checking backup status
- Triggering on-demand backups
- Restoring from backup (in-place or to a new cluster)
- Point-in-time recovery (PITR)
- Inspecting R2 bucket contents

## Troubleshooting

### "Permission denied (publickey)"

Ensure your SSH key is added to the server before running the playbook:
```bash
ssh-copy-id -i ~/.ssh/your-key root@<server-ip>
```

### "Module failed: python3-apt must be installed"

The `package` module needs `python3-apt` in check mode. The module auto-installs it in normal mode. Run without `--check`.

### "The vault password file was not found"

Ensure `BWS_ACCESS_TOKEN` is set in your environment and `bws`/`fnox` are installed (`mise install`).

### Ansible-lint failures

Run linting locally before committing:
```bash
cd infra/ansible
ansible-lint roles/ playbooks/
```
