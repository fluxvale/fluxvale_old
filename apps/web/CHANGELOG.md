# Changelog

All notable changes to the FluxVale Web (React SPA) will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses date-based sections instead of semantic versions.

## [Unreleased]

### Added

- `deleting` pod status with a "Deleting…" badge and transition message — pods now show this status while their K8s resources are torn down asynchronously after delete (fluxvale-h0l)

### Changed

- Brand identity migrated from indigo/violet/cyan to the amber "Flux Stream" system — primary color, logo mark, and brand gradients now use the amber ramp anchored at `oklch(72% 0.17 55)`; status colors (green for healthy/running) kept separate so they read distinct from the brand primary
- `Button` and `ConfirmDialog` now use semantic tokens (`bg-primary`, `bg-danger`) instead of raw color classes, fixing token-convention violations that predated the migration

### Added

- Component library built on Radix UI Primitives — 38 components covering forms, overlays, feedback, data display, navigation, and FluxVale-domain modules (LogViewer, ResourceGauge, UsageMeter, RegionPicker, DeploymentStepper, etc.). Token-driven, fully typed, with Storybook 10 stories and dark mode support
- Storybook prototypes for the dashboard and marketing page designs (Pages → Prototypes) with light/dark mode toggle

### Changed

- Logout now uses OIDC RP-initiated logout with `id_token_hint` — the backend captures the ID token during login, builds the Authentik end-session URL at logout time, and the frontend navigates there so Authentik ends the SSO session and redirects to the landing page without a confirmation page

### Fixed

- Pod status badge now reflects real readiness — a new `starting` state is shown between `deploying` and `running`, status polling continues until the pod is actually serving traffic, and the detail page surfaces `deployed_at` in the timeline. Previously the badge flipped to `running` the moment Kubernetes acknowledged the manifest, before the container was listening
- Form validation errors from the API now name the failing field — JSON:API error `source.pointer` (e.g. `/data/attributes/user_id`) is parsed and prefixed to the detail, so users see "user_id is required" instead of a bare "is required"
- Logout silently re-authenticated the user instead of ending the session — `useLogout` cleared the auth cache before navigating, which triggered a race condition where `useRequireAuth` redirected to `/login` and the `LoginPage` auto-redirected to OIDC login before the Authentik end-session URL could load
- Logout redirect to Authentik used a generic end-session URL instead of the application-specific one — the `AUTHENTIK_BASE_URL` env var must now include the full OIDC application path (e.g. `https://id.fluxvale.com/application/o/fluxvale-staging`)

### Added

- Public marketing landing page shown to logged-out visitors at `/` — the root route now renders the dashboard for authenticated users and the landing page for everyone else (GitHub-style conditional routing)

## [2026-05-23]

### Added

- Initial React 19 single-page application with Vite 6 (#10)
- TypeScript 5.8 with strict type checking (#10)
- Magic link authentication flow — login, email delivery, and token verification (#11)
- Dashboard with user session management (#11)
- Auto-generated TypeScript types from Phoenix OpenAPI spec (#10, #11)
- TanStack Query for server state management and caching (#10, #11)
- Tailwind CSS v4 for styling (#10)
- API client with JSON:API helpers for Phoenix backend communication (#10)
- Vite proxy configuration for local development with Phoenix (#10)
- Comprehensive test suite with Vitest and React Testing Library (#10, #11)
- CI/CD pipeline with lint, typecheck, test, coverage, and build stages (#10)

[Unreleased]: https://github.com/fluxvale/fluxvale/compare/HEAD...HEAD
[2026-05-23]: https://github.com/fluxvale/fluxvale/commits/main?since=2026-05-23&until=2026-05-23
