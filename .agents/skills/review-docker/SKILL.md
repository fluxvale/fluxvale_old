---
name: review-docker
description: Deep code review skill for Dockerfiles, container images, and containerization best practices. Checks for image security, layer optimization, multi-stage builds, and health checks. Provides specific fix suggestions.
when_to_use: Activate when reviewing Dockerfiles, docker-compose files, or container-related configurations. Called from quality-gate Step 9 when Docker files changed.
---

# Docker / Containerization Code Review

This skill guides a focused, one-shot code review of Docker and containerization changes. It covers Dockerfiles, image security, build optimization, and container runtime best practices.

## When to Use

- When `Dockerfile`, `docker-compose.yml`, or `.dockerignore` files are in the PR diff
- When container-related configurations change (e.g., `.github/workflows` with Docker build steps)
- When reviewing image build scripts or container orchestration configs

**Never use this skill for:** Kubernetes manifests, Terraform configs, or application code.

## Review Checklist

### Dockerfile Structure

1. **Base Images**
   - Use official, minimal base images (`alpine`, `distroless`, `slim`)
   - Pin image tags with specific versions, not `latest`
   - Use multi-arch images if deploying to multiple platforms
   - Prefer distroless or scratch for final production images
   ```dockerfile
   # GOOD
   FROM elixir:1.17-alpine AS builder
   FROM gcr.io/distroless/static-debian12:latest

   # BAD
   FROM ubuntu:latest
   ```

2. **Multi-Stage Builds**
   - Use multi-stage builds to reduce final image size
   - Separate build dependencies from runtime dependencies
   - Copy only necessary artifacts between stages
   - Name stages descriptively (`builder`, `runtime`, `test`)
   ```dockerfile
   # Build stage
   FROM node:20-alpine AS builder
   WORKDIR /app
   COPY package*.json ./
   RUN npm ci
   COPY . .
   RUN npm run build

   # Runtime stage
   FROM nginx:alpine AS runtime
   COPY --from=builder /app/dist /usr/share/nginx/html
   ```

3. **Layer Optimization**
   - Order commands by change frequency (least frequent first)
   - Combine related commands with `&&`
   - Remove unnecessary files in the same layer they're created
   - Use `.dockerignore` to prevent unnecessary file copying
   ```dockerfile
   # GOOD — dependencies first (cache-friendly)
   COPY package*.json ./
   RUN npm ci
   COPY . .

   # BAD — COPY . . invalidates cache on every code change
   COPY . .
   RUN npm ci
   ```

4. **Command Best Practices**
   - Use `CMD` for default container command
   - Use `ENTRYPOINT` for executables that should always run
   - Use `exec` form `CMD ["executable", "param1"]` for proper signal handling
   - Don't use `ENTRYPOINT` shell form if you need `docker run` overrides
   ```dockerfile
   # GOOD
   CMD ["mix", "phx.server"]
   ENTRYPOINT ["/app/bin/start"]

   # BAD
   CMD mix phx.server
   ```

### Security

1. **Non-Root User**
   - Create and use a non-root user
   - Set `USER` directive before `CMD` or `ENTRYPOINT`
   - Use numeric UID/GID (not names) for compatibility
   - Don't run as root in production
   ```dockerfile
   # GOOD
   RUN addgroup -g 1000 appgroup && adduser -u 1000 -G appgroup -D appuser
   USER 1000:1000
   CMD ["myapp"]

   # BAD
   # No USER directive — runs as root
   ```

2. **Secrets**
   - Never hardcode secrets in Dockerfiles
   - Use BuildKit secrets for build-time secrets
   - Use runtime environment variables or secret mounts
   - Don't commit `.env` files
   ```dockerfile
   # GOOD — BuildKit secret
   RUN --mount=type=secret,id=npmrc,target=/root/.npmrc npm ci

   # BAD
   ENV API_KEY=secret123
   ```

3. **Image Scanning**
   - Scan images for vulnerabilities before deployment
   - Use tools like Trivy, Snyk, or Docker Scout
   - Fix or suppress known vulnerabilities
   - Use minimal base images to reduce attack surface
   ```bash
   trivy image myapp:latest
   docker scout cves myapp:latest
   ```

4. **Capabilities**
   - Drop unnecessary capabilities
   - Don't use `--privileged` unless absolutely necessary
   - Use `--security-opt` for additional hardening
   - Run read-only root filesystems where possible
   ```dockerfile
   # GOOD — read-only root fs
   FROM alpine
   RUN apk add --no-cache curl
   VOLUME /tmp
   USER 1000
   CMD ["curl", "https://example.com"]
   ```

### Build Optimization

1. **Dependency Caching**
   - Copy dependency manifests before source code
   - Install dependencies before copying application code
   - Use lock files (`package-lock.json`, `mix.lock`) for reproducible installs
   - Separate `devDependencies` from `dependencies`
   ```dockerfile
   # GOOD — cache-friendly
   COPY package*.json ./
   RUN npm ci --only=production
   COPY . .
   ```

2. **Layer Caching**
   - Minimize layers by combining commands
   - Clean up package managers in the same layer
   - Use `--no-cache` flags for package managers
   - Don't create unnecessary intermediate layers
   ```dockerfile
   # GOOD — single layer
   RUN apk add --no-cache \
       curl \
       jq \
       && rm -rf /var/cache/apk/*

   # BAD — multiple layers
   RUN apk add curl
   RUN apk add jq
   ```

3. **Image Size**
   - Use `.dockerignore` to exclude unnecessary files
   - Remove build artifacts and caches
   - Use `RUN --mount=type=cache` for build caches
   - Compress layers with `docker-squash` if needed
   ```dockerfile
   # .dockerignore
   node_modules
   .git
   *.md
   .env
   dist/
   ```

### Runtime

1. **Health Checks**
   - Define `HEALTHCHECK` in Dockerfile
   - Use appropriate intervals and timeouts
   - Check application-specific endpoints, not just port availability
   - Handle graceful shutdowns
   ```dockerfile
   HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
     CMD curl -f http://localhost:4000/health || exit 1
   ```

2. **Signal Handling**
   - Use `exec` form `CMD` for proper signal propagation
   - Handle `SIGTERM` for graceful shutdown
   - Don't run shell scripts that swallow signals
   - Use `dumb-init` or `tini` for init system if needed
   ```dockerfile
   # GOOD
   CMD ["mix", "phx.server"]

   # BAD — shell form swallows signals
   CMD mix phx.server
   ```

3. **Environment Variables**
   - Use `ENV` for build-time constants
   - Don't use `ENV` for secrets
   - Document required environment variables
   - Provide sensible defaults
   ```dockerfile
   ENV MIX_ENV=prod
   ENV PORT=4000
   ```

4. **Volumes**
   - Use `VOLUME` for persistent data
   - Don't store application code in volumes
   - Use named volumes or bind mounts appropriately
   - Document volume requirements

### Docker Compose

1. **Service Definitions**
   - Define services with clear names
   - Use `depends_on` for startup order
   - Set `restart` policies appropriately
   - Use `healthcheck` per service
   ```yaml
   services:
     web:
       build: ./apps/web
       ports:
         - "3000:3000"
       depends_on:
         api:
           condition: service_healthy
       restart: unless-stopped
       healthcheck:
         test: ["CMD", "curl", "-f", "http://localhost:3000/health"]
         interval: 30s
         timeout: 5s
         retries: 3
   ```

2. **Networking**
   - Use custom networks for service isolation
   - Don't expose ports unnecessarily
   - Use `internal: true` for internal-only networks
   - Document exposed ports

3. **Volumes**
   - Use named volumes for data persistence
   - Use bind mounts for development only
   - Set appropriate volume permissions
   - Document volume data lifecycle

4. **Environment**
   - Use `.env` files for local development
   - Don't commit `.env` files to git
   - Use Docker secrets for production
   - Document required environment variables

### CI/CD Integration

1. **Build Context**
   - Use minimal build contexts (`.dockerignore`)
   - Use BuildKit for advanced features
   - Cache layers between builds
   - Tag images with git SHA for traceability
   ```bash
   docker build --build-arg MIX_ENV=prod -t myapp:${GITHUB_SHA} .
   ```

2. **Registry**
   - Use private registries for production images
   - Tag images with version and SHA
   - Scan images before pushing
   - Sign images with Docker Content Trust or Cosign

3. **Testing**
   - Test containers after build
   - Run smoke tests in CI
   - Test multi-arch builds if needed
   - Validate health checks

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: Dockerfile
LINE: 5
ISSUE: Running as root user (security risk)
SEVERITY: critical
FIX:
  # Before
  FROM node:20
  WORKDIR /app
  COPY . .
  CMD npm start

  # After
  FROM node:20-alpine
  WORKDIR /app
  RUN addgroup -g 1000 appgroup && adduser -u 1000 -G appgroup -D appuser
  COPY --chown=1000:1000 . .
  USER 1000:1000
  CMD ["npm", "start"]
```

Severity levels:
- **critical**: Running as root, hardcoded secrets, privileged containers, no health checks
- **high**: Large image size, no multi-stage build, missing `.dockerignore`, latest tag
- **medium**: Suboptimal layer caching, missing signal handling, no non-root user
- **low**: Missing comments, style inconsistency, unnecessary layers

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `Dockerfile`, `docker-compose.yml`, or `.dockerignore` files change:

```
Task: Review the following Docker diff using the review-docker skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Dockerfile
```
