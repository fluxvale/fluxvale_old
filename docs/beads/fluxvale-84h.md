# fluxvale-84h: Improve K8s Client test coverage

## Goal

Increase test coverage for `FluxVale.Clients.K8s.Client` from 14.2% to 90%+ by writing comprehensive unit tests for all GenServer callbacks and kubeconfig loading paths.

## Context

The K8s Client GenServer (`apps/platform/lib/flux_vale/clients/k8s/client.ex`) had only 4 basic tests covering the "disabled" (enabled: false) code path. The GenServer callbacks (`init`, `handle_call`) and kubeconfig loading paths (`load_from_file`, `load_from_base64`, `load_in_cluster`, `reload`) were completely untested at 14.2% coverage.

This also serves a dual purpose: the platform Docker image needs rebuilding to deploy the Authentik OIDC code merged June 8, and a meaningful code change to `apps/platform/` will trigger the `platform-publish` CI workflow.

## Decisions

- Used Mimic to mock `Kubereq.Kubeconfig.load/1` and `File.exists?/1` rather than requiring a real kubeconfig file
- Added `Mimic.copy(Kubereq.Kubeconfig)` and `Mimic.copy(File)` to `test_helper.exs` for global availability
- Used `start_supervised!/1` for GenServer tests to guarantee cleanup between tests
- Tests cover: start_link (enabled/disabled), enabled?, connected?, kubeconfig, reload, init (success/failure), handle_call (:kubeconfig with nil state), and all load_kubeconfig paths (file, base64, in-cluster, no source, invalid base64, priority order)

## Results

- K8s Client coverage: 14.2% → 92.0%
- Overall platform coverage: 86.2% → 93.4%
- 19 tests added (from 4 to 19)

## Reference

- `apps/platform/test/flux_vale/clients/k8s/client_test.exs` — new comprehensive tests
- `apps/platform/test/test_helper.exs` — added Mimic.copy for Kubereq.Kubeconfig and File
- `apps/platform/lib/flux_vale/clients/k8s/client.ex` — source under test

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-10
- **Merged via:** PR #132
- **Outcome:** K8s Client test coverage improved from 14.2% to 92.0% (overall platform 86.2% → 93.4%). 19 new tests covering all GenServer callbacks and kubeconfig loading paths. Also triggers platform Docker image rebuild needed for Authentik OIDC deployment.
