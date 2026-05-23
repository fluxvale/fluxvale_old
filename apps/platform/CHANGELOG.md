# Changelog

All notable changes to the FluxVale Platform (Phoenix API) will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-05-23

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

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/platform-v0.1.0...HEAD
[0.1.0]: https://github.com/fluxvale/fluxvale/releases/tag/platform-v0.1.0
