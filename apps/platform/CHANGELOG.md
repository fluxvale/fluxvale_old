# Changelog

All notable changes to the FluxVale Platform (Phoenix API) will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Initial Phoenix 1.8 API with Ash Framework domain-driven design
- Magic link authentication with email delivery via Brevo
- User domain with Ash resources (registration, profiles)
- Token domain for secure magic link generation and verification
- App/Pod management domain for PaaS container orchestration
- Kubernetes integration via Kubereq for in-cluster API access
- OpenAPI spec generation with `mix ash.gen.openapi`
- Health check endpoint at `/api/health` for load balancer/FluxCD probes
- PostgreSQL database with Ecto migrations
- Comprehensive test suite with ExUnit, Mox, and ExCoveralls
- CORS and security middleware configuration

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/HEAD...HEAD
