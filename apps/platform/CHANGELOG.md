# Changelog

All notable changes to the FluxVale Platform (Phoenix API) will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses date-based sections instead of semantic versions.

## [Unreleased]

### Fixed

- Pod deletion no longer fails when Kubernetes is unreachable — K8s teardown now runs asynchronously via an AshOban trigger (pod enters a `:deleting` status), so the delete request always returns success and cleanup retries in the background with Oban observability (fluxvale-h0l)
- Metered pods (those with billing usage records) now delete cleanly — `billing_usage_records.pod_id` is nilified on pod deletion (`on_delete: :nilify`) instead of blocking it, while retaining the accounting history (fluxvale-h0l)

### Changed

- Logout endpoint now returns JSON with `end_session_url` (OIDC RP-initiated logout with `id_token_hint`) when an ID token is in the session, or empty JSON `{}` in dev mode — previously returned 204 No Content

### Added

- OIDC ID token captured during Authentik callback and stored in the session for RP-initiated logout

### Removed

- Magic link authentication removed in favor of Authentik OIDC (fluxvale-0vj.3)

## [2026-05-23]

### Added

- Initial Phoenix 1.8 API with domain-driven design (#1, #8)
- Ash Framework with OpenAPI spec generation (#8)
- Magic link authentication system (#9, #14)
- User domain with Ash resources for registration and profiles (#9)
- Token domain for secure magic link generation and verification (#9)
- App/Pod management domain for PaaS container orchestration (#20, #21)
- Kubernetes integration via Kubereq for in-cluster API access (#17, #18)
- Health check endpoint at `/api/health` for load balancer and FluxCD probes (#79)
- PostgreSQL database with Ecto migrations (#1)
- Comprehensive test suite with ExUnit and ExCoveralls (#1, #3)
- Credo and Dialyzer static analysis (#4, #5)

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/HEAD...HEAD
[2026-05-23]: https://github.com/fluxvale/fluxvale/commits/main?since=2026-05-23&until=2026-05-23
