# Rotating the Ansible Vault Password

The Ansible Vault password protects `group_vars/all/secrets.yml`, which contains the Bitwarden Secrets Manager access token. It is stored locally in `~/.ansible_vault_pass` and is **never committed to the repository**.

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

### 2. Update the Local Vault Password File

```bash
# Overwrite the local vault password file
echo 'NEW_PASSWORD_HERE' > ~/.ansible_vault_pass
chmod 600 ~/.ansible_vault_pass
```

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

### 5. Share the New Password Securely

The new vault password must be shared with **every engineer who runs Ansible playbooks** against live servers. Use a secure channel:

- **Preferred:** Your team's shared password manager (e.g., Bitwarden, 1Password)
- **Never:** Chat, email, or unencrypted files

Each engineer updates their own `~/.ansible_vault_pass` locally.

## Initial Setup (New Engineer Onboarding)

If you are joining the project and need the vault password for the first time:

1. Ask the project owner for the current vault password (via secure channel)
2. Create the vault password file:
   ```bash
   echo 'VAULT_PASSWORD_HERE' > ~/.ansible_vault_pass
   chmod 600 ~/.ansible_vault_pass
   ```
3. Verify it works:
   ```bash
   cd infra/ansible
   ansible-vault view group_vars/all/secrets.yml
   ```

## Important Notes

- **`~/.ansible_vault_pass` is never committed** — it lives in your home directory and is excluded from git by design
- **The vault password is separate from the Bitwarden SM access token** — they serve different purposes and should be rotated independently
- **`ansible.cfg` does NOT reference `vault_password_file`** — this path is added locally by each engineer (e.g., via `ANSIBLE_VAULT_PASSWORD_FILE` env var or a local override) to avoid breaking CI
- **If you forget the vault password**, the secrets in `group_vars/all/secrets.yml` are irrecoverable. Store a backup in the team's password manager
- **After rotation, all engineers must update their local `~/.ansible_vault_pass`** before running any playbooks
