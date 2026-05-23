# Changelog

All notable changes to the FluxVale monorepo will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Each app maintains its own detailed changelog; this file provides a high-level overview.

## App Changelogs

- [Platform (Phoenix API)](apps/platform/CHANGELOG.md)
- [Web (React SPA)](apps/web/CHANGELOG.md)

## [Unreleased]

### Added

#### Platform

- Initial Phoenix 1.8 API with Ash Framework
- Magic link authentication system
- Kubernetes integration for container orchestration
- See [apps/platform/CHANGELOG.md](apps/platform/CHANGELOG.md) for full details

#### Web

- Initial React 19 SPA with TypeScript and Vite
- Magic link authentication UI
- Auto-generated API types from OpenAPI
- See [apps/web/CHANGELOG.md](apps/web/CHANGELOG.md) for full details

#### Infrastructure

- FluxCD GitOps deployment pipeline
- Kustomize manifests for staging and production environments
- Independent app versioning (`platform-v*` / `web-v*` release tags)
- Traefik ingress controller with TLS via cert-manager
- Kubernetes secret management via Ansible/Bitwarden (fnox role)
- GitHub Actions CI with automated PR-based production deploys
- Staging environment tracks `main` branch with rolling `staging` image tags

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/HEAD...HEAD
