# SFTPGo operator runbook

Operating the shared SFTPGo gateway (`infra/flux/base/sftpgo-gateway/`) and its
per-pod sidecars (fluxvale-vfz). The validated local-kind reference for every
recipe below is `infra/kubernetes/sftpgo-gateway-poc/README.md` — if a command
here disagrees with that PoC, the PoC is the source of truth (it was run green).

This runbook exists to save the next SFTPGo task (fluxvale-vfz.3 auth,
fluxvale-vfz.4 credential-provisioning API) from re-discovering three
non-obvious behaviors that each cost the vfz.7 session a research round.

## 1. Checking Community vs Enterprise gating — verify in source, not the docs URL

`docs.sftpgo.com` now redirects into the `/enterprise/` tree, and the
`sftpfs` doc lives at `docs.sftpgo.com/enterprise/sftpfs/`. **The URL path is
not a reliable gate signal** — it made `sftpfs` look Enterprise-only when it is
Community.

To check whether a feature is in the Community (AGPLv3) image
`ghcr.io/drakkan/sftpgo`, look at the source in `drakkan/sftpgo`:

- `internal/vfs/<name>fs.go` files licensed AGPLv3 with **no build-tag** are
  Community (always compiled in).
- Conditionally-compiled backends ship a `<name>fs_disabled.go` pair
  (`s3fs`, `gcsfs`, `azblobfs`).
- `sftpfs.go` has **no** `_disabled.go` pair and no build-tag → it **is**
  Community. (Verified for SFTPGo v2.7.4.)

## 2. Creating an sftpfs-backed gateway user via REST

The gateway proxies a user's file operations to that user's per-pod sidecar over
SFTP (`sftpgo.app-<id8>.svc:2022`). Create such a user with
`POST /api/v2/users`. Two gotchas:

### `filesystem.provider` is an int, SFTP = 5

| 0 | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Local | S3 | GCS | Azure | Crypted | **SFTP** | HTTP |

(Enum: `sftpgo/sdk` `kms/filesystem.go` — `SFTPFilesystemProvider = 5`.)

### `sftpconfig.password` is a KMS object, not a string

The sftpfs password is a `kms.BaseSecret` object:

```json
"password": { "status": "Plain", "payload": "the-sidecar-user-password" }
```

`SecretStatus` is a **string** enum: `Plain` / `AES-256-GCM` / `Secretbox`.
`Plain` means SFTPGo encrypts it at rest on save. Passing a bare string here
fails with:

```
400 cannot unmarshal string into Go struct field SFTPFsConfig.filesystem.sftpconfig.password of type kms.BaseSecret
```

Note the **top-level user `password`** IS a plain string — only the sftpfs
password is the object.

### Working request shape

```bash
# Bearer token from basic admin auth:
TOKEN=$(curl -s -u "$ADMIN:$ADMIN_PASS" http://<gateway>:8080/api/v2/token \
  | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')

curl -s -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -X POST http://<gateway>:8080/api/v2/users \
  -d '{
    "status": 1,
    "username": "p<id8>",
    "password": "PUserPass1!",
    "home_dir": "/",
    "permissions": {"/": ["*"]},
    "filesystem": {
      "provider": 5,
      "sftpconfig": {
        "endpoint": "sftpgo.app-<id8>.svc.cluster.local:2022",
        "username": "sideuser",
        "password": {"status": "Plain", "payload": "SideUserPass1!"}
      }
    }
  }'
```

## 3. Default-admin bootstrap needs a username + password env pair

`SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true` **alone** crash-loops with:

> to create the default admin you need to set the env vars
> `SFTPGO_DEFAULT_ADMIN_USERNAME` and `SFTPGO_DEFAULT_ADMIN_PASSWORD`

Set all three together:

```bash
SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true
SFTPGO_DEFAULT_ADMIN_USERNAME=admin
SFTPGO_DEFAULT_ADMIN_PASSWORD=<secret>
```

Notes:
- v2.7.4 has **no `sftpgo cli` subcommand** (`unknown command "cli"`). User/admin
  provisioning is REST, or the WebAdmin first-run page. The REST API requires a
  bearer token from `GET /api/v2/token` (basic admin auth).
- WebAdmin can be disabled on the public binding
  (`SFTPGO_HTTPD__BINDINGS__0__ENABLE_WEB_ADMIN=false`) so only the WebClient is
  exposed; admin still works via REST.
- **Prod:** provision the admin via a Secret — extend
  `infra/ansible/roles/fnox/defaults/main.yml` `fnox_platform_secrets` (Bitwarden
  `infrastructure` project). Never commit a password to a manifest. The env-pair
  bootstrap above is PoC-only.

## 4. SFTPGo regenerates SSH host keys on every restart

Default `sftpd.host_keys: []` → a new host key on each start. Consequences:
- Client `known_hosts` breaks across a pod restart (the local-kind PoC re-runs
  `ssh-keyscan` before each connect to paper over this).
- The `filesystem.sftpconfig.fingerprints` MITM-hardening on gateway sftpfs
  users is only meaningful if the sidecar's host key is stable.

For prod, persist host keys via SFTPGo's **native `checkHostKeyAutoGeneration`**
(`internal/sftpd/server.go:923`): set `sftpd.host_keys` to absolute paths on a
PVC and SFTPGo creates each key on first boot if missing (idempotent — guarded
by `os.Stat ... ErrNotExist`). The basenames **MUST** be `id_rsa` / `id_ecdsa` /
`id_ed25519` (OpenSSH convention); any other name is refused with
`"non-existent host key will not be created"`. Example from the shipped gateway
Deployment (`infra/flux/base/sftpgo-gateway/deployment.yaml`):

```yaml
env:
  - name: SFTPGO_SFTPD__HOST_KEYS__0
    value: /var/lib/sftpgo/id_ed25519
  - name: SFTPGO_SFTPD__HOST_KEYS__1
    value: /var/lib/sftpgo/id_rsa
  - name: SFTPGO_SFTPD__HOST_KEYS__2
    value: /var/lib/sftpgo/id_ecdsa
```

No initContainer needed — SFTPGo's startup-time auto-generation handles it.
Keys live at the PVC root alongside the SQLite DB.

> ⚠️ **`sftpgo gen host_keys` does not exist.** Earlier drafts of this runbook
> and the vfz.7 PoC README suggested it aspirationally; `internal/cmd/gen.go`
> registers zero subcommands under `gen` (only `gen completion` and `gen man`
> exist, added via separate files). An initContainer built around it
> CrashLoopBackOffs. Use the native env-var approach above. Shipped in
> fluxvale-vfz.8 (PR #304) — validated on staging (host keys persist across pod
> restarts).

## References

- Gateway manifests: `infra/flux/base/sftpgo-gateway/`
- Local-kind PoC (run green): `infra/kubernetes/sftpgo-gateway-poc/README.md`
- SFTPGo source: <https://github.com/drakkan/sftpgo> (`internal/vfs/sftpfs.go`)
- sftpfs REST docs: <https://docs.sftpgo.com/enterprise/sftpfs/> (URL says
  enterprise, but see §1 — the feature is Community)
- Related tasks: fluxvale-vfz.2 (sidecar), fluxvale-vfz.7 (gateway),
  fluxvale-vfz.3 (auth), fluxvale-vfz.4 (credential API), fluxvale-vfz.8 (staging)
