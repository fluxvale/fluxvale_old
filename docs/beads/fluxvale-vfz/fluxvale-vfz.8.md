# fluxvale-vfz.8 — vfz.7 staging apply: gateway into Flux + relocate server SSH off :22 + socat NodePort 30022

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.7` (closed, PR #282)

## Goal

Ship the shared SFTPGo gateway (vfz.7, local-kind PoC merged) to the Netcup staging cluster and validate it end-to-end at `sftp.fluxvale.app:22` and `files.fluxvale.app`.

## Context

vfz.7 landed the gateway manifests + a local-kind PoC proving the sftpfs proxy chain (gateway → sidecar → `/data`). The staging apply was **deferred** because it is live-server-execution against the Netcup box:

1. The server's own SSH currently owns host `:22` (`infra/ansible/roles/ssh/defaults/main.yml: ssh_port: 22`; UFW whitelists 22). PikaPods-parity requires SFTP on `:22`, so host SSH must move to `22222` first.
2. The gateway's SFTP NodePort (`30022`) must be forwarded from host `:22` via the existing socat pattern (`infra/ansible/roles/traefik_routing`).
3. The gateway isn't wired into `infra/flux/kustomization.yaml` yet — Flux won't reconcile it until then.
4. The gateway's default-admin bootstrap is hardcoded to PoC env vars in the README; prod must provision via a Secret (fnox/Bitwarden).
5. SFTPGo regenerates SSH host keys on every restart by default (`sftpd.host_keys: []`); staging needs stable host keys so client `known_hosts` and the sidecar `fingerprints` hardening (.3/.4) stay valid.

This is the **only remaining P0** in the vfz epic and unblocks nothing further code-wise (vfz.9 is a spike; vfz.4 is backend code that doesn't need staging to build). It does, however, de-risk the staging path for everything downstream.

## Decisions

### Workflow shape: one PR for config + one gated live-apply session

- **PR (this worktree):** all Ansible defaults, Flux kustomization wiring, deployment.yaml Secret env reference, fnox secret entry. Shippable, reviewable, no live execution.
- **Live-apply session (after merge):** SSH into Netcup, re-apply changed roles + Flux sync. **Live-server-execution — gated on explicit engineer permission.** `live-server-testing` skill will be loaded before any apply, with a presented change summary and rollback plan.

Splitting code from execution is the standard pattern for live-infra changes: the PR captures intent and config; the live session executes it with rollback on standby.

### SSH-port relocation: 22 → 22222

- `infra/ansible/roles/ssh/defaults/main.yml`: `ssh_port: 22 → 22222`.
- `infra/ansible/roles/ufw/defaults/main.yml`: the existing port-22 entry stays (now serves SFTP via socat → NodePort 30022) but its comment flips from "SSH with rate limiting" to "SFTP gateway (socat → NodePort 30022)"; **add** port `22222` as the new SSH entry with `rule: limit` (same brute-force protection the old 22 entry had). The 22 entry's `rule` changes from `limit` to `allow` (SFTP rate-limiting is handled by SFTPGo, not UFW — and `limit` on a proxied port would throttle the socat → NodePort hop, not the real client).
- `infra/ansible/roles/fail2ban/defaults/main.yml`: `fail2ban_ssh_port: ssh → 22222` so the jail monitors the relocated SSH daemon, not the SFTP port.
- **Chicken-and-egg:** after the first run reconfigures sshd to 22222, subsequent Ansible runs must connect on 22222. Engineer updates `inventory.yml` `ansible_port: 22222` between the first and second run. Established sessions stay alive across the sshd restart (sshd child processes don't get killed); only new connections require the new port. The ansible-provisioning skill's safety rules apply: keep one existing session open, test a NEW connection on 22222 before closing it.

### SFTP NodePort socat forward

- `infra/ansible/roles/traefik_routing/defaults/main.yml` `traefik_routing_port_forwards`: append `{ host_port: 22, node_port: 30022, comment: "SFTP gateway" }`.
- The role's existing template (`traefik-port-forward.service.j2`) generates a `traefik-port-forward-22.service` systemd unit running `socat TCP-LISTEN:22,fork,reuseaddr TCP:127.0.0.1:30022`. No template change needed — adding the list entry is sufficient.
- Port 22 must be freed (SSH relocation above) **before** this service can bind. Apply order matters (see Validation).

### Wire gateway into Flux

- `infra/flux/kustomization.yaml` `resources:` append `- base/sftpgo-gateway`.
- Per AGENTS.md FluxCD conventions: `base/` is final (no overlay layer), and the sftpgo-gateway kustomization already sets `namespace: platform` — so it lands correctly when referenced from the root.

### Gateway admin via Secret (no committed password)

- `infra/ansible/roles/fnox/defaults/main.yml` `fnox_platform_secrets`: add a new entry
  ```yaml
  - name: sftpgo-gateway-admin
    namespace: platform
    profile: "infrastructure"
    fnox_key: SFTPGO_DEFAULT_ADMIN_PASSWORD
    k8s_key: SFTPGO_DEFAULT_ADMIN_PASSWORD
  ```
  (The username is fixed as `admin` by SFTPGo's default-admin bootstrap, so it can stay in the manifest as a plain env value. Only the password is secret. The Bitwarden "infrastructure" project already exists — same profile `authentik-secret-key` uses.)
- The Bitwarden secret `SFTPGO_DEFAULT_ADMIN_PASSWORD` must be created in the infrastructure project **before the live apply** (engineer adds it via `bws` or the Bitwarden UI). Generation: 32-byte random base64, or a strong memorable — SFTPGo accepts either.
- `infra/flux/base/sftpgo-gateway/deployment.yaml`: add three env vars to the sftpgo container —
  - `SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true` (plain value; idempotent — SFTPGo ignores it once the admin exists)
  - `SFTPGO_DEFAULT_ADMIN_USERNAME=admin` (plain value)
  - `SFTPGO_DEFAULT_ADMIN_PASSWORD` → `valueFrom.secretKeyRef` on `sftpgo-gateway-admin`
- The bootstrap is **first-boot only**: once the SQLite DB has the admin row, these env vars are no-ops. So a rolling restart post-Secret-apply bootstraps the admin cleanly.

### Gateway SSH host-key persistence (vfz.7 hardening, tracked here)

- **Use SFTPGo's native `checkHostKeyAutoGeneration`** (internal/sftpd/server.go:923) — set `SFTPGO_SFTPD__HOST_KEYS__0/1/2` to absolute paths on the data PVC and SFTPGo creates each key on first boot if missing (idempotent — guarded by `os.Stat ... ErrNotExist`).
- **Basenames MUST be `id_rsa` / `id_ecdsa` / `id_ed25519`** (OpenSSH convention). SFTPGo's switch on `filepath.Base(k)` only accepts these three; any other basename is refused with `"non-existent host key will not be created"`.
- **No initContainer.** An earlier draft used `sftpgo gen host_keys <dir>` in an initContainer, but automated review (PR #304) caught that `gen host_keys` is not a real SFTPGo subcommand (`internal/cmd/gen.go` registers no subcommands) — the initContainer would CrashLoopBackOff. SFTPGo's startup-time auto-generation is the supported path and needs no extra container.
- Paths live at the PVC root (`/var/lib/sftpgo/id_*`) alongside the SQLite DB — the PVC root always exists, so no `mkdir` is needed.
- This keeps client `known_hosts` stable across restarts and is a prerequisite for the `.3`/`.4` `fingerprints` hardening (sidecar host-key pinning) — a moving target would make pinning impossible.

### UFW rule-type change is not idempotent (live-apply hazard)

- `community.general.ufw` wraps the `ufw` CLI, which does NOT replace rules on rule-type change: issuing `ufw allow 22/tcp` while a `ufw limit 22/tcp` rule exists inserts a NEW rule rather than replacing the old one. UFW is first-match-wins, so the stale `limit` rule (from the pre-vfz.8 defaults) would keep rate-limiting the socat → NodePort 30022 hop, defeating the rationale for switching to `allow`.
- **Live-apply remediation:** before re-running the `ufw` role against Netcup, manually delete the stale limit rule:
  ```bash
  ufw status numbered       # locate the stale "limit 22/tcp" entry
  ufw delete <N>            # remove it (answer y)
  ```
  Then run the role; the new `allow` rule inserts cleanly. Verify post-run: `ufw status | grep -E '22/tcp|22222/tcp'` should show exactly one `22/tcp ALLOW` and one `22222/tcp LIMIT`.
- Optional follow-up (out of scope here): make the ufw role self-heal stale rule types via an explicit `ufw --force delete limit 22/tcp` task gated on the configured rule differing.

### Out of scope (deferred)

- **Sidecar host-key fingerprints** (`filesystem.sftpconfig.fingerprints` on gateway sftpfs users): deferred to `.3`/`.4` user-provisioning automation — vfz.8 only ships the gateway, not the user-provisioning layer.
- **MetalLB for a dedicated LB IP** (removing the NodePort/socat layer): future hardening, tracked in vfz.7 Decisions.
- **PostgreSQL data provider** for the gateway: SQLite+PVC is sufficient for single-replica staging; PG remains the HA upgrade path.

## References

- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.7` (PR #282, closed — manifests + PoC)
- Sibling: `fluxvale-vfz.3` (auth integration, closed), `fluxvale-vfz.4` (credential API, open)
- Files touched (PR):
  - `infra/ansible/roles/ssh/defaults/main.yml` — ssh_port
  - `infra/ansible/roles/ufw/defaults/main.yml` — port whitelist
  - `infra/ansible/roles/fail2ban/defaults/main.yml` — fail2ban_ssh_port
  - `infra/ansible/roles/traefik_routing/defaults/main.yml` — port_forwards
  - `infra/ansible/roles/fnox/defaults/main.yml` — fnox_platform_secrets
  - `infra/flux/kustomization.yaml` — resources list
  - `infra/flux/base/sftpgo-gateway/deployment.yaml` — env + initContainer
- Files executed (live apply): the above roles' tasks; Flux reconcile on the Netcup cluster.

## Validation

### PR-side (offline, runs in CI)

- `ansible-lint` on `infra/ansible/` (existing CI job).
- `tofu validate` / `helm lint` if applicable (Flux kustomization changes — `kustomize build infra/flux/` should emit the sftpgo-gateway resources).
- `yamllint` on changed YAML defaults.
- `kustomize build infra/flux/base/sftpgo-gateway/` produces a valid Deployment with the new env + initContainer.

**Results (2026-07-20, pre-push):**
- ✅ `kubectl kustomize infra/flux/` (root) — builds cleanly, sftpgo-gateway included
- ✅ `kubectl kustomize infra/flux/base/sftpgo-gateway/` — renders Deployment with initContainer `generate-host-keys`, env `SFTPGO_DEFAULT_ADMIN_PASSWORD` (secretKeyRef on `sftpgo-gateway-admin`), `SFTPGO_SFTPD__HOST_KEYS__0/1/2`
- ✅ `ansible-lint roles/` — 0 failures, 0 warnings (47 files processed)
- ✅ YAML syntax valid on all 7 changed files (PyYAML `safe_load_all`)

**Runtime validation (2026-07-20, local kind):** After automated review caught two critical bugs in the initial draft (a non-existent `sftpgo gen host_keys` command in an initContainer + wrong key basenames), the fix was validated end-to-end on a local kind cluster.

- ✅ Pod reaches `Ready` (no initContainer CrashLoopBackOff) — the fix dropped the broken initContainer entirely and uses SFTPGo's native `checkHostKeyAutoGeneration`.
- ✅ SFTPGo auto-generated all three host keys on first boot at `/var/lib/sftpgo/{id_ed25519,id_rsa,id_ecdsa}` (verified via `ls` + gateway logs: `"No host keys configured and \"id_rsa\" does not exist; try to create a new host key"`). No `"non-existent host key will not be created"` warnings — basenames are correct.
- ✅ **Persistence across restart**: force-deleted the pod, waited for a new one, captured fingerprints:
  - RSA: `SHA256:Z6kLVf71g6VHZGIGGp4gRTstif3QlFWsS8CkIwCHjgo`
  - ECDSA: `SHA256:DlSTKXKuCz3gEKfRm1PsAMZ5N8M/g8uKtQF/vVTFjc4`
  - Ed25519: `SHA256:O6vs70NXdyQ/78XWx94hAWlg5HgWIM8Xzwz08I9cJKE`
  After restart, the same three fingerprints loaded from the PVC — no regeneration. Restart logs show `"Host key ... loaded"` with NO `"does not exist; try to create"` messages.
- ✅ Admin bootstrap via `secretKeyRef` + `SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true` works — logs show `"no admins found, try to create the default one"`. Idempotent on subsequent restarts.
- ✅ SQLite data provider (`sftpgo.db`) persists on the PVC alongside the host keys.

### Live-apply (after merge, gated on permission)

Sequencing matters — apply in this order:

1. **Relocate server SSH → 22222.** Run the `ssh` + `ufw` + `fail2ban` roles with the new defaults. **Before the ufw role runs**, manually delete the stale `limit 22/tcp` rule left by the pre-vfz.8 defaults (UFW is first-match-wins and `community.general.ufw` doesn't replace rules on rule-type change — see Decisions): `ufw status numbered` → `ufw delete <N>`. **Keep the current SSH session open**, test a NEW connection on 22222 from a second terminal, then update `inventory.yml` `ansible_port: 22222`. Only close the old session after the new one works.
2. **Add SFTP socat forward.** Run the `traefik_routing` role — it creates `traefik-port-forward-22.service` (socat :22 → :30022). Verify with `systemctl status traefik-port-forward-22` and `ss -tlnp | grep ':22 '`.
3. **Apply the gateway Secret.** Run the `fnox` role (or just the fnox task for `sftpgo-gateway-admin`) — creates the K8s Secret in `platform` from Bitwarden.
4. **Wire + sync Flux.** Push the merged commit; Flux reconciles `infra/flux/` → creates the gateway Deployment/Services/IngressRoute in `platform`. Verify with `kubectl -n platform get deploy,pod,svc,ingressroute -l app.kubernetes.io/name=sftpgo-gateway`.
5. **End-to-end validation:**
   - `sftp -P 22 p<id8>@sftp.fluxvale.app` with a real per-pod user (created via REST) — upload + readback.
   - `curl -I https://files.fluxvale.app` → 200/302 (WebClient login redirect).
   - `kubectl -n platform logs deploy/sftpgo-gateway` shows no `login without host key validation` warnings for the sidecar (once `.3`/`.4` set fingerprints; for vfz.8 the warning is expected and acceptable).
   - Certificate: `kubectl -n platform get certificate` shows `wildcard-fluxvale-app-tls` Ready=True (Reflector-replicated — should already be there from vfz.7).

### Rollback

- **SSH relocation:** revert defaults, re-run ssh role (port goes back to 22), revert inventory `ansible_port`. The old session is the safety net — never close it until the new port is confirmed.
- **SFTP forward:** `systemctl disable --now traefik-port-forward-22.service` frees host :22 immediately; revert defaults to keep it gone on next run.
- **Gateway:** remove `- base/sftpgo-gateway` from `infra/flux/kustomization.yaml` or `kubectl -n platform delete deploy,svc,ingressroute -l app.kubernetes.io/name=sftpgo-gateway`. PVC can be retained or wiped (`kubectl -n platform delete pvc sftpgo-gateway`) depending on whether we want to preserve the user DB.

## Completion

- **Status:** Closed — PR-side config delivered; live staging apply pending (see Outcome)
- **Claimed at:** 2026-07-20
- **Merged via:** PR #304
- **Outcome:** PR-side config delivered via PR #304 (all Ansible defaults + Flux wiring + gateway deployment env/initContainer). **Live staging apply is the remaining execution step** — gated on explicit engineer permission per the AGENTS.md Live Server Execution Rule. When the apply completes, fill the Validation > Live-apply section above with actual results. The `bd` issue stays `in_progress` until the apply validates end-to-end.
