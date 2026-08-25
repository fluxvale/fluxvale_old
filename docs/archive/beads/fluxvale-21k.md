# fluxvale-21k: Add init container for database migrations and run production schema setup

## Goal
Ensure database migrations run automatically on every deployment by adding a Kubernetes init container to the platform deployment. Also run the one-time production migration to initialize the currently empty schema.

## Context
Email sending was failing because the production database had no `users` table. The `FluxVale.Release.migrate/0` function exists but was never being called. The database schema needs to be created before the application can function.

## Decisions
- **Use an init container in the Kubernetes Deployment** rather than a Dockerfile step or CI job. This is the K8s-native approach: runs on every pod creation with access to the live database and secrets.
- **Use the same Docker image** for the init container as the main app container — no extra image needed.
- **Set `PHX_SERVER=false` and `K8S_ENABLED=false`** in the init container to avoid unnecessary service startup during migration.
- **Allocate minimal resources** for the init container (100m CPU, 128Mi memory) since it's short-lived.

## Related Issues
- fluxvale-t6n (missing PHX_HOST) — discovered while debugging email failures

## Outcome
- `infra/flux/base/apps/platform-deployment.yaml` updated with `migrate` init container
- Production database schema initialized
- Future deployments will automatically run pending migrations before app startup

## References
- `infra/flux/base/apps/platform-deployment.yaml`
- `apps/platform/lib/flux_vale/release.ex`
- `apps/platform/Dockerfile`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-27
- **Merged via:** PR #112
- **Outcome:** Added init container for automatic DB migrations. Production schema initialized successfully.
