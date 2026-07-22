# SFTPGo Gateway — local kind PoC

End-to-end validation of the shared SFTPGo gateway's sftpfs proxy on a local
kind cluster. This is NOT shipped to staging/prod (Flux is not installed on
local kind; the gateway manifests in `infra/flux/base/sftpgo-gateway/` are
applied directly here).

## What the PoC proves

- The SFTPGo **Community** image (`ghcr.io/drakkan/sftpgo`) accepts an
  **sftpfs**-backed user (`filesystem.provider: 5`) — the core license
  assumption behind the gateway architecture.
- SFTP login at the gateway → proxied via sftpfs → the per-pod sidecar → a
  file written lands at `/data` on the sidecar's PVC.
- The WebClient HTTP surface responds (WebAdmin is disabled on the gateway's
  public binding; admin runs via REST).
- SFTPGo's sftp connection cache (pooling) activates for sidecar connections.

## Architecture under test

```
curl/sftp -> gateway (platform ns, :2022) -> sftpfs -> sidecar
   (app-poctest ns, svc "sftpgo" :2022) -> /data (PVC)
```

The synthetic sidecar (`sidecar.yaml`) mimics what `fluxvale-vfz.2` deploys per
SFTP-enabled pod: same image, ports 2022/8080, PVC at `/data`, ClusterIP Service
named `sftpgo`.

## Prerequisites

```bash
make dev-cluster                       # local kind cluster
export KUBECONFIG=.kube/fluxvale-dev-kubeconfig.yaml
```

## Steps

```bash
# 1. Apply the gateway + synthetic sidecar.
kubectl create ns platform
kubectl apply -k ../../flux/base/sftpgo-gateway/
kubectl apply -f sidecar.yaml

# 2. Bootstrap a default admin on each instance (PoC convenience; for prod the
#    admin is provisioned via a Secret/documented step — not committed to git).
kubectl set env -n platform      deploy/sftpgo-gateway \
  SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true \
  SFTPGO_DEFAULT_ADMIN_USERNAME=admin SFTPGO_DEFAULT_ADMIN_PASSWORD='FluxValeAdmin1!'
kubectl set env -n app-poctest   deploy/sftpgo-sidecar \
  SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true \
  SFTPGO_DEFAULT_ADMIN_USERNAME=admin SFTPGO_DEFAULT_ADMIN_PASSWORD='FluxValeAdmin1!'
kubectl rollout status -n platform    deploy/sftpgo-gateway
kubectl rollout status -n app-poctest deploy/sftpgo-sidecar

# 3. On the SIDECAR, create the internal user the gateway connects as (home /data).
kubectl -n app-poctest port-forward deploy/sftpgo-sidecar 18081:8080 &
TOKEN=$(curl -s -u 'admin:FluxValeAdmin1!' http://127.0.0.1:18081/api/v2/token | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
curl -s -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -X POST \
  http://127.0.0.1:18081/api/v2/users \
  -d '{"status":1,"username":"sideuser","password":"SideUserPass1!","home_dir":"/data","permissions":{"/":["*"]}}'
# (kill the port-forward)

# 4. On the GATEWAY, create an sftpfs user pointing at the sidecar (provider 5 = SFTP).
kubectl -n platform port-forward deploy/sftpgo-gateway 18080:8080 &
TOKEN=$(curl -s -u 'admin:FluxValeAdmin1!' http://127.0.0.1:18080/api/v2/token | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
curl -s -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -X POST \
  http://127.0.0.1:18080/api/v2/users \
  -d '{"status":1,"username":"puser","password":"PUserPass1!","home_dir":"/","permissions":{"/":["*"]},"filesystem":{"provider":5,"sftpconfig":{"endpoint":"sftpgo.app-poctest.svc.cluster.local:2022","username":"sideuser","password":{"status":"Plain","payload":"SideUserPass1!"}}}}'
# (kill the port-forward)

# 5. SFTP a file through the gateway and verify it lands at /data on the sidecar.
kubectl -n platform port-forward deploy/sftpgo-gateway 20022:2022 &
ssh-keygen -R "[127.0.0.1]:20022" 2>/dev/null
ssh-keyscan -p 20022 -t ed25519,rsa,ecdsa 127.0.0.1 2>/dev/null >> ~/.ssh/known_hosts
echo "hello via sftpgo gateway proxy" > /tmp/poc-test.txt
curl -u 'puser:PUserPass1!' --upload-file /tmp/poc-test.txt 'sftp://127.0.0.1:20022/poc-test.txt'
# (kill the port-forward)

kubectl exec -n app-poctest deploy/sftpgo-sidecar -- cat /data/poc-test.txt
# Expected: hello via sftpgo gateway proxy
```

## Notes / hardening for production

- The gateway logs `login without host key validation, please provide at least a
  fingerprint!` for each sidecar. Prod user provisioning (`.3`/`.4`) should set
  `filesystem.sftpconfig.fingerprints` to the sidecar's host key to prevent MITM.
- The default-admin bootstrap env vars here are PoC-only. Prod provisions the
  admin via a Secret (extend `infra/ansible/roles/fnox/defaults/main.yml`
  `fnox_platform_secrets`) — never commit a password to the manifest.
- SFTPGo regenerates SSH host keys on every restart (default `host_keys: []`);
  the PoC re-runs `ssh-keyscan` before each connect to handle this. Prod should
  persist host keys via SFTPGo's native `checkHostKeyAutoGeneration` — set
  `SFTPGO_SFTPD__HOST_KEYS__0/1/2` to absolute paths on a PVC with basenames
  `id_ed25519` / `id_rsa` / `id_ecdsa` (OpenSSH convention; any other basename
  is refused). No initContainer needed. Shipped in fluxvale-vfz.8 (PR #304). See
  `docs/infra/sftpgo-operator.md` §4.
