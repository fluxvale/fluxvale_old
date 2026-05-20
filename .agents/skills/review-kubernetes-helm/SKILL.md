---
name: review-kubernetes-helm
description: Deep code review skill for Kubernetes manifests and Helm values. Checks for security contexts, resource limits, idempotency, namespace isolation, and Helm chart best practices.
when_to_use: Activate when reviewing changes to infra/kubernetes/ or infra/helm/ files. Called from quality-gate Step 9 when K8s or Helm files changed.
---

# Kubernetes / Helm Code Review

This skill guides a focused, one-shot code review of Kubernetes and Helm configuration changes. It covers manifests, Helm values, CRDs, and cluster security.

## When to Use

- When `infra/kubernetes/**` or `infra/helm/**` files are in the PR diff
- When `.yaml` files in `infra/` change that contain Kubernetes resources
- When reviewing Helm chart values, templates, or CRD definitions

**Never use this skill for:** Ansible playbooks, Terraform configs, or application code.

## Review Checklist

### Kubernetes Manifests

1. **API Version & Kind**
   - Verify `apiVersion` is current (e.g., `apps/v1` for Deployments, not `extensions/v1beta1`)
   - Check `kind` is correct and supported in the cluster version
   - CRDs should use the correct API group (e.g., `traefik.io/v1alpha1`)

2. **Metadata**
   - Every resource must have `name` and `namespace`
   - Use labels consistently:
     - `app.kubernetes.io/name: <app-name>`
     - `app.kubernetes.io/managed-by: fluxvale`
     - `app.kubernetes.io/version: <version>`
   - Add `fluxvale.io/` labels for FluxVale-specific metadata
   ```yaml
   metadata:
     name: my-app
     namespace: fluxvale-production
     labels:
       app.kubernetes.io/name: my-app
       app.kubernetes.io/managed-by: fluxvale
       fluxvale.io/environment: production
   ```

3. **Security Contexts**
   - Always set `securityContext` at pod and container level
   - `runAsNonRoot: true` is mandatory
   - `readOnlyRootFilesystem: true` for immutable containers
   - `allowPrivilegeEscalation: false`
   - Drop all capabilities: `capabilities: drop: [ALL]`
   - Use specific `runAsUser` UID (not root/0)
   ```yaml
   securityContext:
     allowPrivilegeEscalation: false
     capabilities:
       drop:
         - ALL
     readOnlyRootFilesystem: true
     runAsNonRoot: true
     runAsUser: 65532
   ```

4. **Resource Limits**
   - Always specify `resources.requests` and `resources.limits`
   - Requests should reflect actual usage
   - Limits should prevent runaway resource consumption
   - Use reasonable defaults for the environment
   ```yaml
   resources:
     requests:
       cpu: 100m
       memory: 128Mi
     limits:
       cpu: 500m
       memory: 256Mi
   ```

5. **Health Checks**
   - Define `livenessProbe` for crash detection
   - Define `readinessProbe` for traffic routing
   - Use `startupProbe` for slow-starting containers
   - Set appropriate timeouts and thresholds
   ```yaml
   livenessProbe:
     httpGet:
       path: /health
       port: 8080
     initialDelaySeconds: 30
     periodSeconds: 10
   ```

6. **Pod Disruption Budgets**
   - Define `PodDisruptionBudget` for multi-replica workloads
   - Set `minAvailable` or `maxUnavailable`
   - Critical for cluster upgrades and node drains

7. **Affinity & Anti-Affinity**
   - Use `podAntiAffinity` to spread pods across nodes
   - Use `podAffinity` for co-locating dependent pods
   - Set `topologyKey: kubernetes.io/hostname` for node spread
   ```yaml
   affinity:
     podAntiAffinity:
       preferredDuringSchedulingIgnoredDuringExecution:
         - weight: 100
           podAffinityTerm:
             labelSelector:
               matchExpressions:
                 - key: app
                   operator: In
                   values:
                     - my-app
             topologyKey: kubernetes.io/hostname
   ```

8. **Service Accounts**
   - Create dedicated service accounts per app
   - Don't use `default` service account
   - Bind minimal RBAC permissions
   - Automount service account token only when needed
   ```yaml
   automountServiceAccountToken: false
   ```

9. **Secrets & ConfigMaps**
   - Never store secrets in plain text in manifests
   - Use Kubernetes Secrets or external secret managers
   - Mark sensitive env vars with `valueFrom.secretKeyRef`
   - Don't commit base64-encoded secrets to git
   ```yaml
   # GOOD
   env:
     - name: DATABASE_URL
       valueFrom:
         secretKeyRef:
           name: app-secrets
           key: database-url
   ```

10. **Ingress & Routes**
    - Use `IngressRoute` (Traefik CRD) or standard `Ingress`
    - Specify `entryPoints` explicitly (web, websecure)
    - Use `HostRegexp` or `Host` matchers correctly
    - Enable TLS for production routes
    ```yaml
    spec:
      entryPoints:
        - web
        - websecure
      routes:
        - match: Host(`app.fluxvale.app`)
          kind: Rule
          services:
            - name: my-app
              port: 80
    ```

### Helm Values

1. **Chart Version Pinning**
   - Pin `version` in Helm commands or `Chart.yaml`
   - Don't use `latest` — reproducible deployments require pinned versions
   ```bash
   helm upgrade --install traefik traefik/traefik --version 35.2.0
   ```

2. **Values Structure**
   - Override only necessary values in custom values files
   - Document why each override is needed
   - Use environment-specific values files (`values-production.yaml`, `values-staging.yaml`)
   - Keep defaults in `values.yaml`, environment specifics in overlay files

3. **Service Configuration**
   - Use `NodePort` for bare-metal (specify `nodePort` values)
   - Use `LoadBalancer` for cloud providers
   - Use `ClusterIP` for internal-only services
   - Document port mappings clearly
   ```yaml
   service:
     type: NodePort
   ports:
     web:
       port: 80
       nodePort: 32080
   ```

4. **Resource Configuration**
   - Set `resources.requests` and `resources.limits` in values
   - Use HPA (HorizontalPodAutoscaler) for auto-scaling
   - Set `replicas` based on environment (1 for dev, 2+ for prod)

5. **Security in Helm**
   - Enable `podSecurityContext` and `securityContext`
   - Set `runAsNonRoot`, `readOnlyRootFilesystem`
   - Drop capabilities in Helm values, not just manifests
   - Use NetworkPolicies if the chart supports them

6. **Persistence**
   - Define `persistentVolumeClaim` for stateful apps
   - Set `storageClassName` explicitly
   - Document data retention policies
   - Use `emptyDir` only for ephemeral caches

### CRDs (Custom Resource Definitions)

1. **Validation**
   - CRDs should have OpenAPI v3 schema validation
   - Define required fields
   - Set field types and formats
   - Add `x-kubernetes-validations` for custom rules

2. **Versioning**
   - Use `v1` or `v1alpha1` consistently
   - Deprecate old versions with `deprecated: true`
   - Provide conversion strategies if needed

3. **Scope**
   - Use `Namespaced` scope for tenant-specific resources
   - Use `Cluster` scope for cluster-wide resources
   - Document the scope in the CRD spec

### Namespace Management

1. **Namespace Isolation**
   - Use separate namespaces per environment (`fluxvale-staging`, `fluxvale-production`)
   - Use `platform` namespace for infrastructure components
   - Use `monitoring` namespace for observability tools
   - Don't deploy apps to `default` namespace

2. **Resource Quotas**
   - Set `ResourceQuota` per namespace
   - Limit CPU, memory, and pod counts
   - Prevent noisy neighbor problems

3. **Network Policies**
   - Default-deny all ingress/egress
   - Allow only necessary traffic explicitly
   - Document allowed connections
   ```yaml
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata:
     name: default-deny
   spec:
     podSelector: {}
     policyTypes:
       - Ingress
       - Egress
   ```

### Security Best Practices

1. **RBAC**
   - Create minimal Roles/RoleBindings
   - Don't use ClusterRole unless necessary
   - Audit `verbs` — allow only required actions (get, list, create, etc.)
   - Avoid wildcard permissions (`verbs: ["*"]`)
   ```yaml
   rules:
     - apiGroups: [""]
       resources: ["pods"]
       verbs: ["get", "list", "watch"]
   ```

2. **Pod Security Standards**
   - Enforce `restricted` Pod Security Standard
   - Use Pod Security Admission or OPA/Gatekeeper
   - Label namespaces for enforcement level
   ```yaml
   labels:
     pod-security.kubernetes.io/enforce: restricted
     pod-security.kubernetes.io/audit: restricted
     pod-security.kubernetes.io/warn: restricted
   ```

3. **Image Security**
   - Use private registries or verified images
   - Pin image digests (SHA) for immutability
   - Scan images for vulnerabilities
   - Don't use `latest` tag in production
   ```yaml
   containers:
     - image: myregistry.io/myapp:v1.2.3@sha256:abc123...
   ```

### Templates & Parameterization

1. **Template Variables**
   - Use `{{ }}` for template variables clearly
   - Provide default values for all variables
   - Validate required variables at deploy time
   - Don't leave unsubstituted placeholders in deployed manifests
   ```yaml
   metadata:
     name: {{APP_NAME}}
     namespace: {{NAMESPACE}}
   ```

2. **Config Management**
   - Use ConfigMaps for non-sensitive configuration
   - Use Secrets for sensitive data
   - Mount configs as files or env vars appropriately
   - Version ConfigMaps alongside deployments

### Observability

1. **Metrics**
   - Enable Prometheus scraping annotations
   - Expose `/metrics` endpoint in apps
   - Use `ServiceMonitor` CRD for Prometheus Operator
   ```yaml
   annotations:
     prometheus.io/scrape: "true"
     prometheus.io/port: "9090"
   ```

2. **Logging**
   - Log to stdout/stderr (don't write to files in containers)
   - Use structured logging (JSON)
   - Set appropriate log levels
   - Don't log sensitive data

3. **Tracing**
   - Add OpenTelemetry instrumentation
   - Propagate trace context between services
   - Use Jaeger or Tempo for trace storage

### Validation & Testing

1. **YAML Validation**
   - Run `kubectl apply --dry-run=client` to validate syntax
   - Use `kubeconform` or `kubeval` for schema validation
   - Check with `yamllint` for formatting
   ```bash
   kubectl apply --dry-run=client -f manifest.yaml
   kubeconform -strict manifest.yaml
   ```

2. **Helm Lint**
   - Run `helm lint` on charts before committing
   - Use `helm template` to render and inspect output
   - Test with `helm install --dry-run` or `helm test`
   ```bash
   helm lint ./my-chart
   helm template my-release ./my-chart --values values.yaml
   ```

3. **Kustomize**
   - If using Kustomize, validate with `kustomize build`
   - Check overlay consistency
   - Test base + overlay combinations

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: infra/kubernetes/templates/deployment.yaml
LINE: 25
ISSUE: Missing security context (container runs as root)
SEVERITY: critical
FIX:
  # Before
  containers:
    - name: app
      image: myapp:v1

  # After
  containers:
    - name: app
      image: myapp:v1
      securityContext:
        allowPrivilegeEscalation: false
        runAsNonRoot: true
        runAsUser: 65532
```

Severity levels:
- **critical**: Missing security context, exposed secrets, overly permissive RBAC
- **high**: Missing resource limits, no health checks, deprecated API versions
- **medium**: Missing labels, suboptimal affinity, no PodDisruptionBudget
- **low**: Missing annotations, style inconsistency, documentation gaps

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `infra/kubernetes/**` or `infra/helm/**` files change:

```
Task: Review the following Kubernetes/Helm diff using the review-kubernetes-helm skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Kubernetes manifest
```
