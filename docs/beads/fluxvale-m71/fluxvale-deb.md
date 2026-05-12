# Task 2.3: FluxCD Bootstrap

**Beads ID:** `fluxvale-deb`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

FluxCD operator installed on **prod and staging** clusters, watching the Git repo for cluster-specific configurations. Customer cluster is managed imperatively by Phoenix.

## Ansible Role: `fluxcd`

- [ ] Install FluxCD CLI locally (`mise` already has `flux2`)
- [ ] Bootstrap FluxCD on k3s-prod:

```bash
flux bootstrap git \
  --url=ssh://git@github.com/FluxVale/fluxvale.git \
  --branch=main \
  --path=infra/flux/nuremberg/prod \
  --private-key-file=<path-to-deploy-key>
```

- [ ] Bootstrap FluxCD on k3s-staging:

```bash
flux bootstrap git \
  --url=ssh://git@github.com/FluxVale/fluxvale.git \
  --branch=main \
  --path=infra/flux/nuremberg/staging \
  --private-key-file=<path-to-deploy-key>
```

- [ ] Verify: `flux check` for both clusters shows all controllers healthy

### Bootstrap Path Strategy per Region

```
infra/flux/
├── nuremberg/
│   ├── prod/
│   │   ├── platform/         # Traefik, cert-manager, CNPG for prod
│   │   └── apps/             # FluxVale app deployment for prod
│   ├── staging/
│   │   ├── platform/         # Traefik, cert-manager, CNPG for staging
│   │   └── apps/             # FluxVale app deployment for staging
│   └── base/                 # Shared base manifests
└── singapore/                # Future region (same structure)
```

## Acceptance Criteria

- [ ] `flux check` returns all controllers healthy for prod and staging
- [ ] `flux get kustomizations` shows root kustomizations as Ready for both
- [ ] Git repository is connected and Flux can read from it
