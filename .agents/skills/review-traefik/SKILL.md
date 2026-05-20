---
name: review-traefik
description: Deep code review skill for Traefik ingress controller configuration, IngressRoutes, middlewares, and TLS/certificate management. Checks for routing security, middleware chains, and certificate validity. Provides specific fix suggestions.
when_to_use: Activate when reviewing Traefik configs, IngressRoutes, middlewares, or certificate-related files. Called from quality-gate Step 9 when Traefik files changed.
---

# Traefik / cert-manager Code Review

This skill guides a focused, one-shot code review of Traefik and cert-manager configuration changes. It covers IngressRoutes, middlewares, TLS, entrypoints, and certificate management.

## When to Use

- When `infra/helm/traefik/**` or `infra/kubernetes/ingress-routes/**` files change
- When reviewing IngressRoute CRDs, Traefik values, or middleware configs
- When certificate or TLS configurations are modified

**Never use this skill for:** General Kubernetes manifests, application code, or non-ingress configurations.

## Review Checklist

### IngressRoutes

1. **Syntax & Structure**
   - Use correct `apiVersion: traefik.io/v1alpha1`
   - Specify `kind: IngressRoute`
   - Set `metadata.name` and `metadata.namespace`
   - Use Traefik v3 syntax (not v2)
   ```yaml
   apiVersion: traefik.io/v1alpha1
   kind: IngressRoute
   metadata:
     name: app-ingress
     namespace: fluxvale-production
   ```

2. **EntryPoints**
   - Specify `entryPoints` explicitly (web, websecure, staging, stagingsecure)
   - Don't rely on default entrypoints
   - Use `websecure` for production TLS
   - Use `web` for HTTP (redirects to HTTPS)
   ```yaml
   spec:
     entryPoints:
       - web
       - websecure
   ```

3. **Routes**
   - Use `Host()` or `HostRegexp()` matchers correctly
   - Use Traefik v3 backtick syntax: `Host(\`app.fluxvale.app\`)`
   - Specify `kind: Rule` for route rules
   - Define services with name and port
   ```yaml
   routes:
     - match: Host(`app.fluxvale.app`)
       kind: Rule
       services:
         - name: app-service
           port: 80
   ```

4. **Middlewares**
   - Apply middlewares in the correct order (chains matter)
   - Use `stripPrefix` for path stripping
   - Use `redirectScheme` for HTTP→HTTPS redirects
   - Use `basicAuth` or `forwardAuth` for authentication
   - Use `rateLimit` for rate limiting
   ```yaml
   middlewares:
     - name: https-redirect
     - name: strip-api-prefix
     - name: rate-limit
   ```

5. **TLS**
   - Enable TLS on production routes
   - Use `certResolver` for automatic certificates
   - Use `tls: {}` for default certificate
   - Don't enable TLS on internal/non-public routes unnecessarily
   ```yaml
   tls:
     certResolver: letsencrypt
   ```

### Helm Values

1. **EntryPoints Configuration**
   - Define all entrypoints explicitly
   - Set `expose: true` for public entrypoints
   - Set `expose: false` for internal entrypoints (dashboard)
   - Map NodePorts for bare-metal deployments
   ```yaml
   ports:
     web:
       port: 80
       expose: true
       nodePort: 32080
     websecure:
       port: 443
       expose: true
       nodePort: 32443
   ```

2. **Providers**
   - Enable `kubernetesCRD` for IngressRoute support
   - Enable `kubernetesIngress` for standard Ingress
   - Set `publishedService` for ingress status updates
   ```yaml
   providers:
     kubernetesIngress:
       enabled: true
       publishedService:
         enabled: true
     kubernetesCRD:
       enabled: true
   ```

3. **Security**
   - Set `podSecurityContext` and `securityContext`
   - Use `runAsNonRoot: true`
   - Drop all capabilities
   - Enable `readOnlyRootFilesystem`
   ```yaml
   podSecurityContext:
     runAsNonRoot: true
   securityContext:
     allowPrivilegeEscalation: false
     capabilities:
       drop:
         - ALL
     readOnlyRootFilesystem: true
     runAsUser: 65532
   ```

4. **Logging**
   - Enable access logs for debugging
   - Set appropriate log levels (WARN for production)
   - Use JSON format for structured logging
   ```yaml
   logs:
     general:
       level: WARN
     access:
       enabled: true
   ```

5. **Metrics**
   - Enable Prometheus metrics
   - Set `disableAPICheck: false`
   - Use ServiceMonitor for Prometheus Operator
   ```yaml
   metrics:
     prometheus:
       service:
         enabled: true
   ```

### Middlewares

1. **HTTPS Redirect**
   - Use `redirectScheme` middleware for HTTP→HTTPS
   - Apply at entrypoint or route level
   - Don't create redirect loops
   ```yaml
   apiVersion: traefik.io/v1alpha1
   kind: Middleware
   metadata:
     name: https-redirect
   spec:
     redirectScheme:
       scheme: https
       permanent: true
   ```

2. **Strip Prefix**
   - Use `stripPrefix` for API path stripping
   - Don't strip too much (preserve version paths)
   - Test with trailing slashes
   ```yaml
   spec:
     stripPrefix:
       prefixes:
         - /api/v1
   ```

3. **Rate Limiting**
   - Use `rateLimit` middleware for API protection
   - Set reasonable limits (100 req/s per IP)
   - Use `sourceCriterion` for IP-based limiting
   ```yaml
   spec:
     rateLimit:
       average: 100
       burst: 200
       sourceCriterion:
         ipStrategy:
           depth: 2
   ```

4. **Authentication**
   - Use `forwardAuth` for OAuth/SSO integration
   - Use `basicAuth` for simple password protection
   - Don't expose auth headers to backends unnecessarily
   - Use `digestAuth` for better security than basic

### Certificates (cert-manager)

1. **ClusterIssuer**
   - Use `ClusterIssuer` for cluster-wide certificates
   - Use `Issuer` for namespace-specific certificates
   - Define ACME solvers (HTTP-01, DNS-01)
   - Use DNS-01 for wildcard certificates
   ```yaml
   apiVersion: cert-manager.io/v1
   kind: ClusterIssuer
   metadata:
     name: letsencrypt
   spec:
     acme:
       server: https://acme-v02.api.letsencrypt.org/directory
       email: admin@fluxvale.app
       solvers:
         - dns01:
             cloudflare:
               apiTokenSecretRef:
                 name: cloudflare-api-token
                 key: token
   ```

2. **Certificate Resources**
   - Define `Certificate` resources for domains
   - Reference the correct `ClusterIssuer`
   - Include all SANs (Subject Alternative Names)
   - Use `secretName` for TLS secret storage
   ```yaml
   apiVersion: cert-manager.io/v1
   kind: Certificate
   metadata:
     name: fluxvale-tls
     namespace: fluxvale-production
   spec:
     secretName: fluxvale-tls-secret
     issuerRef:
       name: letsencrypt
       kind: ClusterIssuer
     dnsNames:
       - fluxvale.app
       - "*.fluxvale.app"
   ```

3. **TLS Secrets**
   - Don't manually create TLS secrets
   - Let cert-manager create and manage them
   - Use `secretName` in IngressRoute for TLS
   - Rotate certificates automatically (cert-manager handles this)

4. **Certificate Validation**
   - Verify certificates are issued successfully
   - Check certificate expiration dates
   - Monitor certificate renewal failures
   - Use `kubectl describe certificate` for troubleshooting

### Routing Best Practices

1. **Path Matching**
   - Use `PathPrefix` for prefix matching
   - Use `Path` for exact matching
   - Don't use overly broad patterns
   - Test path matching with curl
   ```yaml
   routes:
     - match: PathPrefix(`/api`)
       kind: Rule
   ```

2. **Service Configuration**
   - Use Kubernetes service names
   - Specify correct service ports
   - Use `passHostHeader: true` for virtual hosting
   - Configure `responseForwarding` for proper headers
   ```yaml
   services:
     - name: my-service
       port: 80
       passHostHeader: true
   ```

3. **Load Balancing**
   - Use `wrr` (weighted round robin) for weighted distribution
   - Use `lb` for simple load balancing
   - Configure health checks for backends
   - Use sticky sessions if needed
   ```yaml
   services:
     - name: my-service
       port: 80
       sticky:
         cookie:
           name: session
   ```

4. **Error Handling**
   - Define custom error pages
   - Use `errors` middleware for error handling
   - Return proper HTTP status codes
   - Log errors for debugging

### Security

1. **TLS Configuration**
   - Use TLS 1.2+ only
   - Enable HSTS headers
   - Use strong cipher suites
   - Redirect HTTP to HTTPS
   ```yaml
   tls:
     options:
       default:
         minVersion: VersionTLS12
         cipherSuites:
           - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
   ```

2. **Headers**
   - Use `headers` middleware for security headers
   - Set `X-Frame-Options`, `X-Content-Type-Options`
   - Set `Content-Security-Policy` appropriately
   - Remove `Server` header fingerprinting
   ```yaml
   spec:
     headers:
       customResponseHeaders:
         X-Frame-Options: DENY
         X-Content-Type-Options: nosniff
       customRequestHeaders:
         X-Forwarded-Proto: https
   ```

3. **IP Whitelisting**
   - Use `ipWhiteList` middleware for access control
   - Don't rely solely on IP filtering for security
   - Use VPN or private networks for admin interfaces
   - Document allowed IP ranges
   ```yaml
   spec:
     ipWhiteList:
       sourceRange:
         - 192.168.1.0/24
         - 10.0.0.0/8
   ```

### Validation

1. **Syntax Validation**
   - Validate IngressRoute YAML with `kubectl apply --dry-run`
   - Check Traefik values with `helm lint`
   - Verify CRD syntax with `kubeconform`
   - Test routes with `curl` after deployment

2. **Certificate Validation**
   - Check certificate issuance with `kubectl describe certificate`
   - Verify TLS with `openssl s_client -connect`
   - Test HTTPS redirects with `curl -I`
   - Monitor cert-manager logs for errors

3. **Route Testing**
   - Test each route path manually
   - Verify middleware behavior (redirects, stripping)
   - Test with different hosts/headers
   - Monitor Traefik dashboard for route status

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: infra/kubernetes/ingress-routes/production.yaml
LINE: 18
ISSUE: Missing TLS configuration on production route
SEVERITY: critical
FIX:
  # Before
  spec:
    entryPoints:
      - web
      - websecure
    routes:
      - match: Host(`app.fluxvale.app`)
        kind: Rule
        services:
          - name: app
            port: 80

  # After
  spec:
    entryPoints:
      - web
      - websecure
    routes:
      - match: Host(`app.fluxvale.app`)
        kind: Rule
        services:
          - name: app
            port: 80
    tls:
      certResolver: letsencrypt
```

Severity levels:
- **critical**: Missing TLS on production, exposed admin dashboard, certificate expiry
- **high**: Missing HTTPS redirect, overly permissive CORS, missing rate limiting
- **medium**: Missing middlewares, suboptimal path matching, missing health checks
- **low**: Missing comments, naming inconsistency, missing labels

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when Traefik or cert-manager files change:

```
Task: Review the following Traefik/cert-manager diff using the review-traefik skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this IngressRoute
```
