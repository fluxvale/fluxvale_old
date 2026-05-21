# Rotating Bitwarden Secrets Manager Access Tokens

Bitwarden Secrets Manager access tokens should be rotated whenever they are exposed, compromised, or as part of a regular security schedule.

## When to Rotate

- **Immediately** if the token was exposed in chat, logs, or shared files
- **Quarterly** as part of a regular security rotation
- **After any engineer leaves** who had access to the vault password
- **If the machine account shows unexpected activity** in Bitwarden audit logs

## Rotation Process

### 1. Revoke the Old Token in Bitwarden

1. Log into [Bitwarden Secrets Manager](https://vault.bitwarden.eu) (EU server)
2. Navigate to **Machine Accounts**
3. Select the machine account used for FluxVale provisioning
4. Find the current access token and click **Revoke**
5. Confirm the revocation

### 2. Generate a New Token

1. In the same machine account, click **Generate new access token**
2. Copy the new token (format: `0.xxx...`)
3. **Store it temporarily in your password manager** — do not share it in chat

### 3. Update the Ansible Vault File

From the repo root:

```bash
cd infra/ansible

# Create temporary plaintext file with the new token
cat > /tmp/new_secrets.yml << 'EOF'
---
fnox_bw_access_token: "PASTE_NEW_TOKEN_HERE"
EOF

# Re-encrypt with Ansible Vault (use the same vault password as before)
ansible-vault encrypt /tmp/new_secrets.yml --output group_vars/all/secrets.yml

# Delete the temporary plaintext file
rm /tmp/new_secrets.yml
```

### 4. Commit and Push

```bash
git add group_vars/all/secrets.yml
git commit -m "Rotate Bitwarden SM access token"
git push origin $(git branch --show-current)
```

### 5. Update the Server

SSH to the Netcup server and update the environment file:

```bash
ssh root@159.195.151.119

# Update /etc/default/bws with the new token
echo 'BWS_ACCESS_TOKEN=NEW_TOKEN_HERE' > /etc/default/bws
echo 'BWS_SERVER_URL=https://vault.bitwarden.eu' >> /etc/default/bws
chmod 600 /etc/default/bws
```

Or run the Ansible playbook (which will do this automatically):

```bash
cd infra/ansible
ansible-playbook -i inventory.yml playbooks/bootstrap.yml --limit netcup --ask-vault-pass
```

### 6. Verify Everything Works

```bash
# Test fnox can read secrets
ssh root@159.195.151.119 "export BWS_ACCESS_TOKEN=\$(grep BWS_ACCESS_TOKEN /etc/default/bws | cut -d= -f2) && export BWS_SERVER_URL=https://vault.bitwarden.eu && cd /root && /usr/local/bin/fnox get CLOUDFLARE_API_TOKEN"

# Verify the K8s Secret still exists
ssh root@159.195.151.119 "kubectl get secret cloudflare-api-token -n platform -o jsonpath='{.data.api-token}' | base64 -d"
```

Both should return the expected secret value (e.g., `test-token-replace-later` or the real token).

## Important Notes

- **The old token is useless after revocation** — even if it was exposed, it cannot be used
- **The K8s Secret is not deleted during rotation** — it only updates when the Ansible playbook runs the fnox task
- **The vault password is separate from the Bitwarden token** — rotate them on different schedules
- **For vault password rotation, see** [`rotate-ansible-vault-password.md`](rotate-ansible-vault-password.md)
- **Never paste plaintext tokens in chat** — always use Ansible Vault or your password manager
