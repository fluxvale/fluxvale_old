#!/usr/bin/env bash
# Fetches the Ansible Vault password from Bitwarden Secrets Manager.
#
# This script is used as vault_password_file for Ansible, allowing
# engineers and CI pipelines to decrypt vault-encrypted files without
# a local ~/.ansible_vault_pass file.
#
# Requires one of:
#   - fnox CLI (preferred, uses BWS_ACCESS_TOKEN env var)
#   - bws CLI + jq (fallback)
#
# Usage:
#   ANSIBLE_VAULT_PASSWORD_FILE=scripts/ansible-vault-pass.sh ansible-vault view group_vars/all/secrets.yml
#
# Or set it in your environment / ansible.cfg local override.
#
# The ANSIBLE_VAULT_PASSWORD secret must exist in the BW SM infrastructure project.
# See docs/infra/rotate-ansible-vault-password.md for setup instructions.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FNOX_CONFIG="${FNOX_CONFIG:-${SCRIPT_DIR}/../../secrets/fnox.toml}"
BWS_SERVER_URL="${BWS_SERVER_URL:-https://vault.bitwarden.eu}"

if [ -z "${BWS_ACCESS_TOKEN:-}" ]; then
  echo "WARNING: BWS_ACCESS_TOKEN not set — vault decryption will fail." >&2
  echo "Set it to the Bitwarden SM machine account access token." >&2
  exit 0
fi

export BWS_ACCESS_TOKEN
export BWS_SERVER_URL

if command -v fnox &>/dev/null; then
  fnox get --config "${FNOX_CONFIG}" --profile infrastructure ANSIBLE_VAULT_PASSWORD
elif command -v bws &>/dev/null && command -v jq &>/dev/null; then
  bws secret list --server-url "$BWS_SERVER_URL" 2>/dev/null \
    | jq -r '.[] | select(.key == "ANSIBLE_VAULT_PASSWORD") | .value' \
    | head -n 1
else
  echo "ERROR: Neither fnox nor (bws + jq) are installed." >&2
  echo "Install fnox: https://github.com/jdx/fnox" >&2
  echo "Or install bws: https://github.com/bitwarden/sdk-sm/releases" >&2
  exit 1
fi
