# beads Task: m71.16 — CI Docker Images (Phoenix + React)

> **DEPRECATED / SUPERSEDED:** This task has been split into two smaller tasks:
> - **m71.16.1** — Phoenix CI Docker Image (Dockerfile, GHCR push, staging/production deploy automation)
> - **m71.16.2** — React CI Docker Image (Dockerfile, GHCR push)
>
> See the individual planning documents for details:
> - `docs/beads/fluxvale-m71/fluxvale-m71.16.1.md`
> - `docs/beads/fluxvale-m71/fluxvale-m71.16.2.md`

## Summary

Add GitHub Actions workflows for multi-stage Docker builds of `apps/platform` (Phoenix) and `apps/web` (React), pushing images to GHCR. Push-to-main triggers staging deployment; GitHub Releases marked as `latest` trigger production deployment.

## References

- Parent epic: `fluxvale-m71`
- Split into: `fluxvale-m71.16.1`, `fluxvale-m71.16.2`
- Status: **Closed** (superseded)

## Completion

- **Status:** Closed (superseded)
- **Superseded at:** 2026-05-22
