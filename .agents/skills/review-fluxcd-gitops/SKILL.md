---
name: review-fluxcd-gitops
description: Deep code review skill for FluxCD GitOps configurations, Kustomizations, HelmReleases, and GitRepository sources. Checks for sync policies, dependencies, and GitOps best practices. Provides specific fix suggestions.
when_to_use: Activate when reviewing FluxCD configs, Kustomizations, HelmReleases, or GitOps-related files. Called from quality-gate Step 9 when FluxCD files changed.
---

# FluxCD / GitOps Code Review

This skill guides a focused, one-shot code review of FluxCD GitOps configuration changes. It covers Kustomizations, HelmReleases, GitRepositories, and GitOps workflow best practices.

## When to Use

- When `infra/flux/**` or GitOps-related files are in the PR diff
- When reviewing FluxCD Kustomizations, HelmReleases, or sources
- When GitOps deployment configurations are modified

**Never use this skill for:** Application code, Dockerfiles, or non-GitOps infrastructure.

## Review Checklist

### GitRepository Sources

1. **Source Configuration**
   - Use `GitRepository` for Git-based sources
   - Specify `url`, `ref`, and `interval`
   - Use SSH or HTTPS with credentials
   - Set appropriate sync intervals (1m for dev, 5m for prod)
   ```yaml
   apiVersion: source.toolkit.fluxcd.io/v1
   kind: GitRepository
   metadata:
     name: fluxvale-apps
     namespace: flux-system
   spec:
     interval: 1m
     url: https://github.com/fluxvale/fluxvale.git
     ref:
       branch: main
   ```

2. **Authentication**
   - Use `secretRef` for SSH keys or HTTPS tokens
   - Don't hardcode credentials in GitRepository specs
   - Use FluxCD-generated SSH keys (`flux create source git`)
   - Rotate credentials periodically
   ```yaml
   spec:
     secretRef:
       name: fluxvale-git-auth
   ```

3. **Ref Strategy**
   - Use `branch` for continuous deployment
   - Use `tag` or `semver` for versioned releases
   - Use `commit` for pinned deployments
   - Document ref strategy in comments
   ```yaml
   ref:
     branch: main
     # or:
     tag: v1.2.3
     # or:
     semver: ">=1.0.0 <2.0.0"
   ```

### Kustomizations

1. **Kustomization Structure**
   - Use `Kustomization` for applying Kubernetes manifests
   - Specify `sourceRef` pointing to a GitRepository
   - Set `path` to the manifest directory
   - Use `prune: true` for garbage collection
   ```yaml
   apiVersion: kustomize.toolkit.fluxcd.io/v1
   kind: Kustomization
   metadata:
     name: fluxvale-apps
     namespace: flux-system
   spec:
     interval: 10m
     path: ./infra/kubernetes
     prune: true
     sourceRef:
       kind: GitRepository
       name: fluxvale-apps
   ```

2. **Sync Policies**
   - Use `prune: true` to remove deleted resources
   - Use `force: true` for immutable field updates
   - Use `wait: true` for resource readiness
   - Use `timeout` for sync operations
   ```yaml
   spec:
     prune: true
     wait: true
     timeout: 5m
   ```

3. **Dependencies**
   - Use `dependsOn` for ordering Kustomizations
   - Ensure infrastructure is applied before apps
   - Use namespaced references
   - Document dependency chains
   ```yaml
   spec:
     dependsOn:
       - name: infrastructure
       - name: namespaces
         namespace: flux-system
   ```

4. **Health Checks**
   - Enable health checks for deployed resources
   - Check Deployment, StatefulSet, DaemonSet readiness
   - Verify Service and Ingress availability
   - Set `wait: true` for health checks
   ```yaml
   spec:
     wait: true
     healthChecks:
       - apiVersion: apps/v1
         kind: Deployment
         name: my-app
         namespace: fluxvale-production
   ```

5. **Patches**
   - Use `patches` for environment-specific overrides
   - Use `images` for image tag substitution
   - Use `replicas` for scaling
   - Keep patches minimal and documented
   ```yaml
   spec:
     patches:
       - patch: |
           - op: replace
             path: /spec/replicas
             value: 3
         target:
           kind: Deployment
           name: my-app
   ```

### HelmReleases

1. **HelmRelease Configuration**
   - Use `HelmRelease` for Helm chart deployments
   - Specify `chart` source (HelmRepository or GitRepository)
   - Set `interval` for drift detection
   - Use `valuesFrom` or `values` for configuration
   ```yaml
   apiVersion: helm.toolkit.fluxcd.io/v2beta1
   kind: HelmRelease
   metadata:
     name: traefik
     namespace: platform
   spec:
     interval: 5m
     chart:
       spec:
         chart: traefik
         version: "35.2.0"
         sourceRef:
           kind: HelmRepository
           name: traefik
           namespace: flux-system
     values:
       service:
         type: NodePort
   ```

2. **Chart Sources**
   - Use `HelmRepository` for external charts
   - Pin chart versions with `version`
   - Use `GitRepository` for internal/custom charts
   - Verify chart repository URLs
   ```yaml
   apiVersion: source.toolkit.fluxcd.io/v1beta2
   kind: HelmRepository
   metadata:
     name: traefik
     namespace: flux-system
   spec:
     interval: 1h
     url: https://traefik.github.io/charts
   ```

3. **Values Management**
   - Use `values` inline for simple overrides
   - Use `valuesFrom` for ConfigMap/Secret values
   - Don't hardcode sensitive values in HelmReleases
   - Use `valuesFiles` for structured values
   ```yaml
   spec:
     valuesFrom:
       - kind: ConfigMap
         name: traefik-values
         valuesKey: values.yaml
   ```

4. **Rollback & Upgrade**
   - Use `install.remediation.retries` for install failures
   - Use `upgrade.remediation.retries` for upgrade failures
   - Use `upgrade.remediation.strategy` (rollback or uninstall)
   - Set `upgrade.remediation.remediateLastFailure`
   ```yaml
   spec:
     install:
       remediation:
         retries: 3
     upgrade:
       remediation:
         retries: 3
         strategy: rollback
   ```

### GitOps Best Practices

1. **Repository Structure**
   - Organize by environment (`staging/`, `production/`)
   - Use `base/` and `overlays/` for Kustomize
   - Keep manifests DRY (Don't Repeat Yourself)
   - Use `flux-system/` for FluxCD resources
   ```
   infra/
   ├── flux/
   │   ├── gitrepositories/
   │   ├── kustomizations/
   │   └── helmreleases/
   ├── base/
   │   ├── deployment.yaml
   │   ├── service.yaml
   │   └── kustomization.yaml
   └── overlays/
       ├── staging/
       │   └── kustomization.yaml
       └── production/
           └── kustomization.yaml
   ```

2. **Environment Separation**
   - Use separate Kustomizations per environment
   - Use different GitRepository refs for environments
   - Use `targetNamespace` for namespace isolation
   - Don't mix staging and production resources
   ```yaml
   spec:
     targetNamespace: fluxvale-production
   ```

3. **Drift Detection**
   - Set appropriate `interval` for drift detection
   - Use shorter intervals for critical services
   - Use longer intervals for stable infrastructure
   - Monitor drift with `flux get kustomizations`

4. **Garbage Collection**
   - Enable `prune: true` on all Kustomizations
   - Verify deleted resources are removed from cluster
   - Use `prune: false` carefully (document why)
   - Regularly audit orphaned resources

### Security

1. **RBAC**
   - Use minimal RBAC for FluxCD service account
   - Restrict FluxCD to specific namespaces
   - Use impersonation for cross-namespace access
   - Audit FluxCD permissions regularly

2. **Secrets**
   - Use `External Secrets Operator` or `Sealed Secrets` for secrets
   - Don't store plain secrets in Git
   - Use `SOPS` for encrypted secrets in Git
   - Reference secrets by name in manifests
   ```yaml
   spec:
     valuesFrom:
       - kind: Secret
         name: app-secrets
         valuesKey: values.yaml
   ```

3. **Network Policies**
   - Restrict FluxCD controller network access
   - Allow only necessary egress to Git and Helm repositories
   - Use `NetworkPolicy` for controller isolation
   - Document allowed network paths

4. **Source Verification**
   - Use GPG signature verification for Git commits
   - Use `verify` field in GitRepository
   - Verify Helm chart provenance
   - Pin to known-good commits/tags
   ```yaml
   spec:
     verify:
       mode: head
       secretRef:
         name: git-pgp-public-keys
   ```

### Monitoring & Observability

1. **Notifications**
   - Configure `Alert` resources for failures
   - Use `Provider` for Slack/Discord/Teams notifications
   - Set `eventSeverity` for alert filtering
   - Use `eventSources` for targeted alerts
   ```yaml
   apiVersion: notification.toolkit.fluxcd.io/v1beta3
   kind: Alert
   metadata:
     name: fluxvale-alerts
     namespace: flux-system
   spec:
     providerRef:
       name: slack
     eventSeverity: error
     eventSources:
       - kind: Kustomization
         name: "*"
   ```

2. **Metrics**
   - Enable Prometheus metrics for FluxCD controllers
   - Monitor sync duration and success rate
   - Alert on sync failures
   - Use Grafana dashboards for visualization

3. **Logging**
   - Enable structured logging for FluxCD
   - Use JSON format for log parsing
   - Forward logs to centralized logging
   - Set appropriate log levels

### Validation & Testing

1. **Flux CLI**
   - Use `flux build kustomization` to validate manifests
   - Use `flux diff kustomization` to preview changes
   - Use `flux reconcile` for manual sync triggers
   - Use `flux suspend/resume` for maintenance
   ```bash
   flux build kustomization fluxvale-apps --path ./infra/kubernetes
   flux diff kustomization fluxvale-apps
   ```

2. **Kustomize**
   - Validate Kustomize builds locally
   - Use `kustomize build` for preview
   - Test overlays independently
   - Verify resource naming and namespaces
   ```bash
   kustomize build infra/overlays/staging
   ```

3. **Helm**
   - Validate Helm values with `helm lint`
   - Use `helm template` for manifest preview
   - Test chart upgrades with `helm upgrade --dry-run`
   - Verify chart dependencies
   ```bash
   helm lint ./my-chart
   helm template my-release ./my-chart --values values.yaml
   ```

4. **GitOps Testing**
   - Test in a staging cluster before production
   - Use `flux bootstrap` for clean installs
   - Verify rollback procedures
   - Document disaster recovery steps

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: infra/flux/kustomizations/apps.yaml
LINE: 12
ISSUE: Missing prune option (orphaned resources won't be cleaned up)
SEVERITY: high
FIX:
  # Before
  spec:
    interval: 10m
    path: ./infra/kubernetes
    sourceRef:
      kind: GitRepository
      name: fluxvale-apps

  # After
  spec:
    interval: 10m
    path: ./infra/kubernetes
    prune: true
    wait: true
    sourceRef:
      kind: GitRepository
      name: fluxvale-apps
```

Severity levels:
- **critical**: Missing RBAC, exposed secrets in Git, overly broad permissions
- **high**: Missing prune, no health checks, missing chart version pinning
- **medium**: Missing dependsOn, suboptimal intervals, missing notifications
- **low**: Missing comments, naming inconsistency, formatting issues

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when FluxCD or GitOps files change:

```
Task: Review the following FluxCD/GitOps diff using the review-fluxcd-gitops skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Kustomization
```
