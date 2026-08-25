# fluxvale-2h8: Store Ansible Vault Password in Bitwarden SM

## Goal

Eliminate the dependency on a local `~/.ansible_vault_pass` file by storing the Ansible vault password in Bitwarden Secrets Manager and fetching it at runtime via a script.

## Context

The vault password was only stored locally in `~/.ansible_vault_pass`. If lost, the vault was irrecoverable. New engineers needed the password shared manually via a secure channel. There was no recovery mechanism.

## Decisions

- Vault password stored in BW SM as `ansible-vault-password` in the `bw-infrastructure` project
- `scripts/ansible-vault-pass.sh` fetches the password using `fnox` (preferred) or `bws` (fallback)
- `vault_password_file` NOT committed in `ansible.cfg` — allows `ansible-lint` to run in CI without vault access
- Engineers set `ANSIBLE_VAULT_PASSWORD_FILE` in their shell profile (one-time setup)
- `bws` CLI added to `mise.toml` via `github:` backend for local development
- Rotation docs updated to use `ansible-vault rekey` instead of decrypt/copy/re-encrypt (no plaintext on disk)

## Reference

- PR #115
- `infra/ansible/scripts/ansible-vault-pass.sh`
- `infra/secrets/fnox.toml` (added `bw-infrastructure` provider + `ANSIBLE_VAULT_PASSWORD`)
- `docs/infra/rotate-ansible-vault-password.md` (lost password recovery, BW SM backup)
- `docs/infra/server-provisioning.md` (updated onboarding)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-04
- **Merged via:** PR #115
- **Outcome:** Vault password now backed up in BW SM. Engineers fetch it at runtime via script. No local password file needed. Lost password recovery documented. Tested end-to-end on live server (nuremberg).
