# Rotating the Ansible Vault Password

The Ansible Vault password protects `group_vars/all/secrets.yml`, which contains the Bitwarden Secrets Manager access token. It is stored locally in `~/.ansible_vault_pass` and is **never committed to the repository**.

A backup copy of the vault password is stored in Bitwarden Secrets Manager (`ANSIBLE_VAULT_PASSWORD` in the infrastructure project) so it can be recovered if lost.

## When to Rotate

- **Immediately** if the password was exposed in chat, logs, or shared files
- **Quarterly** as part of a regular security rotation
- **After any engineer leaves** who had access to the vault password
- **Whenever you rotate the Bitwarden SM access token** (rotate both together for hygiene)

## Rotation Process

### 1. Re-encrypt secrets.yml with the New Password

From the repo root:

```bash
cd infra/ansible

# Decrypt the current secrets file with the OLD password
ansible-vault decrypt group_vars/all/secrets.yml

# Create a temporary plaintext copy
cp group_vars/all/secrets.yml /tmp/new_secrets.yml

# Re-encrypt with the NEW password
ansible-vault encrypt /tmp/new_secrets.yml --output group_vars/all/secrets.yml
New Vault password: <type new password>
Confirm New Vault password: <type new password again>

# Delete the temporary plaintext file
rm /tmp/new_secrets.yml
```

### 2. Update the Backup in Bitwarden Secrets Manager

Store the new vault password in BW SM so the team can recover it if lost:

1. Log into [Bitwarden Secrets Manager](https://vault.bitwarden.eu) (EU server)
2. Navigate to the **infrastructure** project (`bw-infrastructure`)
3. Find the `ANSIBLE_VAULT_PASSWORD` secret and update its value with the new password
4. Save

### 3. Verify Everything Still Works

```bash
# Test decryption with the new password
ansible-vault view group_vars/all/secrets.yml

# Run a syntax check on the playbook
ansible-playbook -i inventory.yml playbooks/bootstrap.yml --syntax-check
```

### 4. Commit and Push the Re-encrypted File

```bash
git add group_vars/all/secrets.yml
git commit -m "Rotate Ansible Vault password"
git push origin $(git branch --show-current)
```

### 5. Notify the Team

Let engineers know the vault password has been rotated. Since the password is stored in Bitwarden SM and fetched by the script, no local changes are needed — just pull the latest commit.

## Recovering a Lost Vault Password

If you lose your vault password, you can recover it from Bitwarden Secrets Manager:

### Option A: Via the Bitwarden Web UI (simplest)

1. Log into [Bitwarden Secrets Manager](https://vault.bitwarden.eu)
2. Navigate to the **infrastructure** project
3. Find the `ANSIBLE_VAULT_PASSWORD` secret and copy its value
4. Verify it works:
   ```bash
   cd infra/ansible
   ansible-vault view group_vars/all/secrets.yml
   ```

### Option B: Via the vault password script (CI / automated)

If you have `BWS_ACCESS_TOKEN` set (e.g., from a CI secret or another engineer), the `scripts/ansible-vault-pass.sh` script can fetch the vault password automatically:

```bash
export BWS_ACCESS_TOKEN="your-machine-account-token"
cd infra/ansible

# Test that the script works
bash scripts/ansible-vault-pass.sh

# Use it directly with Ansible
ANSIBLE_VAULT_PASSWORD_FILE=scripts/ansible-vault-pass.sh ansible-vault view group_vars/all/secrets.yml
```

### If the Vault Password Was Never Backed Up to BW SM

If the vault password was never stored in Bitwarden SM and is lost:

1. The encrypted `secrets.yml` is **irrecoverable**
2. However, it only contains the `fnox_bw_access_token` (Bitwarden SM machine account token)
3. Generate a new BW SM machine account token:
   - Log into [Bitwarden Secrets Manager](https://vault.bitwarden.eu)
   - Navigate to **Machine Accounts**, select the FluxVale provisioning account
   - Revoke the old token, generate a new one
4. Create a fresh `secrets.yml`:
   ```bash
   cd infra/ansible

   cat > /tmp/new_secrets.yml << 'EOF'
   ---
   fnox_bw_access_token: "PASTE_NEW_TOKEN_HERE"
   EOF

   ansible-vault encrypt /tmp/new_secrets.yml --output group_vars/all/secrets.yml
   rm /tmp/new_secrets.yml
   ```
5. **Back up the new vault password** to Bitwarden SM (step 3 of the rotation process above)
6. Update the server with the new BW token:
   ```bash
   ssh root@<server-ip> "echo 'BWS_ACCESS_TOKEN=NEW_TOKEN' > /etc/default/bws && echo 'BWS_SERVER_URL=https://vault.bitwarden.eu' >> /etc/default/bws && chmod 600 /etc/default/bws"
   ```
8. Commit and push:
   ```bash
   git add group_vars/all/secrets.yml
   git commit -m "Recover: new vault password and BW SM token"
   git push origin $(git branch --show-current)
   ```

## Initial Setup (New Engineer Onboarding)

If you are joining the project and need access to Ansible vault secrets:

1. Install tools via `mise install` (includes `fnox` and `bws`)
2. Set the Bitwarden SM access token in your environment:
   ```bash
   export BWS_ACCESS_TOKEN="ask-the-project-owner-for-this"
   ```
   Add this to your shell profile (`~/.bashrc`, `~/.zshrc`, etc.) so it persists.
3. Verify it works:
   ```bash
   cd infra/ansible
   ansible-vault view group_vars/all/secrets.yml
   ```

No local password file is needed — the script fetches the vault password from Bitwarden SM automatically. Add this to your shell profile (`~/.bashrc`, `~/.zshrc`, etc.):
   ```bash
   export ANSIBLE_VAULT_PASSWORD_FILE="$HOME/Work/FluxVale/fluxvale/infra/ansible/scripts/ansible-vault-pass.sh"
   ```

## Vault Password Script

The `scripts/ansible-vault-pass.sh` script fetches the vault password from Bitwarden SM using `fnox` (or `bws` as a fallback).

**Requirements:**
- `fnox` CLI installed (via `mise install`)
- `bws` CLI installed (via `mise install`)
- `BWS_ACCESS_TOKEN` environment variable set with the machine account token

**Setup — add both to your shell profile:**

```bash
export BWS_ACCESS_TOKEN="your-machine-account-token"
export ANSIBLE_VAULT_PASSWORD_FILE="$HOME/Work/FluxVale/fluxvale/infra/ansible/scripts/ansible-vault-pass.sh"
```

`ansible.cfg` intentionally does NOT reference `vault_password_file` — this allows `ansible-lint` to run in CI without needing vault access. The `ANSIBLE_VAULT_PASSWORD_FILE` environment variable is the local-only override.

For CI pipelines, set `BWS_ACCESS_TOKEN` as a CI secret and `ANSIBLE_VAULT_PASSWORD_FILE` to the script path if vault decryption is needed (e.g., for smoke tests).

## Important Notes

- **No local password file needed** — the vault password is fetched from Bitwarden SM at runtime via the script
- **Two env vars in your shell profile** — `BWS_ACCESS_TOKEN` and `ANSIBLE_VAULT_PASSWORD_FILE` (one-time setup)
- **`ansible.cfg` does NOT reference `vault_password_file`** — this is intentional so `ansible-lint` can run in CI without vault access
- **The vault password is backed up in Bitwarden SM** as `ANSIBLE_VAULT_PASSWORD` in the infrastructure project, so it can always be recovered
- **The vault password is separate from the Bitwarden SM access token** — they serve different purposes and should be rotated independently
- **After rotation, update the `ANSIBLE_VAULT_PASSWORD` secret in Bitwarden SM** — no local file changes needed
