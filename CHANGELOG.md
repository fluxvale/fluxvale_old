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

- Initial Phoenix 1.8 API with Ash Framework domain-driven design — see [apps/platform/CHANGELOG.md](apps/platform/CHANGELOG.md) for full details (#1, #8)
- Magic link authentication with email delivery (#9, #14)
- App/Pod management domain for PaaS container orchestration (#20, #21)
- Kubernetes integration for in-cluster API access (#17, #18)
- Health check endpoint for load balancer and FluxCD probes (#79)
- See [apps/platform/CHANGELOG.md](apps/platform/CHANGELOG.md) for all platform changes

#### Web

- Initial React 19 SPA with TypeScript and Vite — see [apps/web/CHANGELOG.md](apps/web/CHANGELOG.md) for full details (#10)
- Magic link authentication UI (#11)
- Auto-generated API types from OpenAPI (#10, #11)
- See [apps/web/CHANGELOG.md](apps/web/CHANGELOG.md) for all web changes

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/HEAD...HEAD
