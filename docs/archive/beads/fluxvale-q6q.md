# Epic: fluxvale-q6q — Rework create pod flow

## Goal

Lock the create-pod flow to catalog apps only (no custom images), derive image/port from the selected AppVersion server-side, and replace the cluster dropdown with a region selector (EU only for MVP) that resolves to the platform's own K8s cluster via in-cluster config.

## Context

The current create-pod form (`CreatePodForm.tsx`) lets users enter a custom Docker image and port, or optionally pick a catalog app to prefill those fields. For the MVP, we want to constrain users to catalog apps only — the image and port must come from the chosen AppVersion, not user input. The cluster dropdown should become a region radio (EU only), and "EU" should resolve to the same K8s cluster the platform itself runs on.

The backend already supports in-cluster config: when `cluster.kubeconfig_path` is nil, `resolve_kubeconfig_from_cluster` (`pod.ex:466`) falls through to `Client.kubeconfig()`, which auto-discovers the service account token at `/var/run/secrets/kubernetes.io/serviceaccount/token` in staging/prod (`client.ex:198-199`). In dev, `KUBECONFIG_PATH` points to the kind cluster kubeconfig.

The existing `RegionPicker.tsx` component (radio card grid) is built but unused — this epic wires it in.

## Decisions

- **Image/port derivation:** Backend ignores client-sent image/port when `app_version_id` is provided; pulls them from the AppVersion record. Client-sent values still accepted when no app_version_id (backward compat).
- **Region→cluster:** Backend accepts a `region` argument on the create action and resolves it to the active cluster with that region. `cluster_id` still accepted for backward compat.
- **In-cluster config:** EU cluster record has `kubeconfig_path: nil` → auto-discovers in-cluster service account in staging/prod, `KUBECONFIG_PATH` in dev. No kubeconfig files to manage.
- **Custom path removed from UI only:** Backend still supports custom image/port for future use, but the form removes the option.

## Sub-task Breakdown

| Issue | Task | Phase | Status | Depends on |
| --- | --- | --- | --- | --- |
| `fluxvale-q6q.1` | Backend: derive image/port from AppVersion + region→cluster resolution + EU cluster seed | Enabler | Open | — |
| `fluxvale-q6q.2` | Frontend: rework create pod form — catalog-only, region radio, derived fields | Body | Open | `fluxvale-q6q.1` |

## Dependency Graph

```
fluxvale-q6q.1 (backend) → fluxvale-q6q.2 (frontend)
```

## References

- Backend: `pod.ex` (create action, `resolve_kubeconfig_from_cluster`), `cluster.ex` (region attribute), `seeds.ex`
- K8s client: `clients/k8s/client.ex` (in-cluster auto-discovery chain)
- Frontend: `features/pods/components/CreatePodForm.tsx`, `components/ui/RegionPicker.tsx`
- Related closed epic: `fluxvale-deg` (App Catalog Frontend — delivered the app picker + prefill this builds on)

## Validation

- Both children pass their respective quality gates (platform: mix test + coveralls + dialyzer; web: npm run ci)
- Manual: full flow works — browse catalog → install → form with app preselected + EU region → deploy → pod runs in the platform's K8s cluster

## Completion

- **Status:** Closed
- **Started at:** 2026-06-22
- **Closed at:** 2026-06-23
- **Sub-tasks:** 2/2 complete (100%)
- **Outcome:** Delivered the create pod flow rework — catalog-only deployment (no custom images), image/port derived server-side from AppVersion, cluster dropdown replaced with EU-only RegionPicker resolving to the platform's own K8s cluster via in-cluster config. Merged via PRs #204 (q6q.1 backend) and #205 (q6q.2 frontend).
