# FluxVale Web Frontend — AI Navigation Guide

This is a React SPA built with Vite, TypeScript, and TanStack Query for the FluxVale platform frontend.

## Project Overview

- **Framework**: React 19
- **Build Tool**: Vite 6
- **Language**: TypeScript 5.8
- **Styling**: Tailwind CSS v4
- **Data Fetching**: TanStack Query (React Query)
- **Routing**: React Router v7
- **Testing**: Vitest with v8 coverage

## Project Structure

```
apps/web/
├── src/
│   ├── api/              # API layer
│   │   ├── client.ts     # Fetch wrapper with credentials
│   │   ├── jsonapi.ts    # JSON:API transformation helpers
│   │   └── types.ts      # OpenAPI-generated types (auto-generated)
│   ├── components/       # Reusable UI components
│   │   └── ui/          # Base components (Button, Input, etc.)
│   ├── lib/             # Utilities and configurations
│   │   ├── query-client.ts  # TanStack Query client config
│   │   └── utils.ts     # cn() helper for Tailwind
│   ├── pages/           # Page components (route targets)
│   └── main.tsx         # React entry point
├── public/              # Static assets
├── vitest.config.ts     # Vitest + coverage config
├── vite.config.ts       # Vite dev server + proxy config
└── package.json         # Scripts and dependencies
```

## Key Guidelines

### TypeScript Guidelines

- **Always** use explicit types for function parameters and return types where inference is unclear
- **Never** use `any` — use `unknown` with type guards or proper generic types
- **Always** use proper generic constraints for reusable utilities
- Prefer `interface` over `type` for object shapes that may be extended
- Use mapped types and conditional types for advanced type transformations

### React Guidelines

- **Always** use functional components with hooks
- Component files should be named in PascalCase (e.g., `HomePage.tsx`)
- Use React hooks following the rules of hooks (only call at top level, only in React functions)
- Custom hooks should be named with `use` prefix and placed in `src/hooks/` (when created)
- **Never** use class components

### API Client Guidelines

The API client (`src/api/client.ts`) uses native `fetch` with these conventions:

- Always include `credentials: "include"` for session cookie support
- Use `apiFetch<T>()` for type-safe API calls
- Handle errors using the `ApiError` class with status codes
- All endpoints are prefixed with `/api` and proxied to the Phoenix backend

Example:

```typescript
import { apiFetch, ApiError } from "@/api/client";

const data = await apiFetch<User>("/me");
```

### JSON:API Transformation

Use the helpers in `src/api/jsonapi.ts` to flatten JSON:API responses:

```typescript
import { fromJsonApi, withRelationships } from "@/api/jsonapi";

// Simple resource
const user = fromJsonApi({ id: "1", attributes: { name: "John" } });
// Result: { id: "1", name: "John" }

// With relationships
const userWithCompany = withRelationships({
  id: "1",
  attributes: { name: "John" },
  relationships: {
    company: { data: { id: "2", type: "companies" } },
  },
});
// Result: { id: "1", name: "John", companyId: "2" }
```

### TanStack Query Guidelines

- **Always** use the `queryClient` from `src/lib/query-client.ts`
- Define query keys as constants for cache invalidation
- Use proper error handling with error boundaries or error states
- Add `staleTime` and `gcTime` configurations for caching strategies
- Query hooks should be co-located with features (e.g., `src/hooks/useUser.ts`)

#### Status enums and transitional sets

Lifecycle status enums (`PodStatus`, `DomainStatus`) come with a sibling **transitional subset** — the set of states during which the UI keeps polling for updates. Both the enum and its transitional subset **must live in the relevant `*-types.ts` file** as the single source of truth, imported at every call site:

- `TRANSITIONAL_POD_STATUSES` in `src/api/pod-types.ts`
- `DOMAIN_TRANSITIONAL_STATUSES` lives in `src/api/hooks.ts` today (legacy) — when you next touch it, lift it into `domain-types.ts` to match the pod pattern

**Never** inline a transitional-status list at a call site (e.g. `["pending", "deploying"]` inside a component). PR #298 (ozu.5) shipped a bug where `pages/pods/index.tsx` had a third inline copy that missed the new `starting` state, so the list page's "Polling for status updates…" banner silently disappeared during the `starting` phase even though the underlying polling continued for up to 2 minutes. The bug was semantic (typecheck/tests/coverage all passed) and was caught only by an automated review subagent.

When adding a value to a status enum:

1. Update the union type in `*-types.ts`
2. Update every `Record<Status, _>` map that depends on the enum (e.g. `statusVariant`/`statusLabel` in `PodStatusBadge.tsx`) — TypeScript enforces this
3. Update the transitional subset constant in the same file
4. Grep for any `status === "..."` checks that compare against adjacent enum values and add a sibling for the new value

### Tailwind CSS Guidelines

- Tailwind v4 uses `@import "tailwindcss"` syntax in CSS
- **Never** use `@apply` — prefer utility classes directly in JSX
- Use the `cn()` utility from `src/lib/utils.ts` for conditional class merging:

```typescript
import { cn } from "@/lib/utils";

<button className={cn("base-class", isActive && "active-class", className)}>
```

#### Design Tokens (Semantic Color System)

All colors are defined as CSS custom properties in `src/index.css` using Tailwind v4's `@theme` directive. There are two tiers:

1. **Brand tokens** (static, in `@theme`) — the Flux Stream amber ramp `--color-brand-50` … `--color-brand-900` (hue ~55). The source of truth for brand colors. Do not reference these directly in components.
2. **Semantic tokens** (theme-aware, in `:root` / `.dark`) — mapped to Tailwind utilities via `@theme inline`. These are what components should use.

**Always use semantic token utilities, never raw Tailwind color classes.** For example:

| Use                  | Don't use                      |
| -------------------- | ------------------------------ |
| `bg-primary`         | `bg-indigo-600`                |
| `text-content`       | `text-gray-900`                |
| `text-content-muted` | `text-gray-500`                |
| `border-border`      | `border-gray-200`              |
| `bg-surface`         | `bg-white`                     |
| `bg-surface-raised`  | `bg-gray-50`                   |
| `bg-danger`          | `bg-red-600`                   |
| `text-on-primary`    | `text-white` (on `bg-primary`) |
| `focus:ring-ring`    | `focus:ring-indigo-500`        |

**`on-primary`**: Always use `text-on-primary` for text/icons placed on `bg-primary`. It automatically switches to dark text in dark mode (where primary is lighter) to maintain WCAG AA contrast.

**Focus rings**: Use `focus-visible:ring-2 focus-visible:ring-ring` for interactive elements.

Available semantic utilities: `primary`, `primary-hover`, `primary-active`, `primary-muted`, `on-primary` (text/bg color for elements placed on `primary`), `accent`, `accent-secondary`, `surface`, `surface-raised`, `surface-sunken`, `surface-strong` (darker than sunken; card dividers, secondary buttons), `content`, `content-muted`, `content-subtle` (decorative only — placeholders, disabled text, dividers; does not meet WCAG AA for informational text), `border`, `border-strong`, `border-success`, `border-warning`, `border-danger` (status-colored borders for alert/badge outlines), `ring` (focus ring color), `success`, `success-muted` (light bg for success alerts/badges), `warning`, `warning-muted`, `danger`, `danger-muted`, `danger-hover`.

**Brand gradient** (`bg-brand-gradient`): Flux Stream amber tonal ramp (brand-400 → 600 → 700). Reserved for hero/marketing surfaces only (login page, landing page). Do not use for buttons or data UI.

**Dark mode**: tokens are dark-mode-ready via `.dark` class on `<html>`. Components automatically adapt. Toggle by adding/removing `.dark` on the root element. In Storybook, the theme toolbar flips `.dark` on `<html>` via a decorator in `.storybook/preview.ts`.

#### Component Library (`src/components/ui/`)

A full primitive library built on **Radix UI** (`@radix-ui/*`) plus `cmdk` and `lucide-react`. Conventions:

- **Generic primitives** (Button, Badge, Input, Select, Checkbox, Dialog, Drawer, Tooltip, Popover, DropdownMenu, Tabs, Accordion, etc.) wrap Radix and expose the same `cn()`-based className API. Overlays/menus inherit Radix's focus-trap, escape, click-outside, and roving-keyboard handling — do not reimplement those.
- **FluxVale-domain components** (`src/components/ui/` under the `FluxVale/` Storybook folder): `LogViewer`, `ResourceGauge`, `UsageMeter`, `RegionPicker`, `AppCatalogCard`, `PlanCard`, `DeploymentStepper`, `CopyField`. These are PaaS-specific.
- **`prototypes/`**: standalone HTML prototypes (`dashboard.html`, `marketing.html`) served via Storybook's `staticDirs` and embedded in `Pages.stories.tsx` iframes. They have their own `:root` token block + dark-mode toggle and are intentionally isolated from the React app — edit the HTML directly, refresh to iterate. They run in a nested iframe (own `<html>`), so `Pages.stories.tsx` forwards the Storybook toolbar theme via `postMessage` (`{ type: "fluxvale-theme", theme }`); each prototype listens and applies its `data-theme`. The floating toggle still works standalone.
- Every component has a co-located CSF-3 `.stories.tsx`. Render-only showcase stories (Grid, Dashboard, Sizes) include baseline `args` because `StoryObj<typeof meta>` requires `args` when the component has required props.
- **Props typing**: components extending `HTMLAttributes<HTMLDivElement>` must `Omit` any DOM handler whose name collides with a domain callback (e.g. `onSelect`, `onChange`, `title`) to avoid `TS2430`.
- **Icons**: use `lucide-react` (already a dependency) for all icons. (The hand-rolled `Icon.tsx` was removed in `fluxvale-ma6.10` — all consumers migrated to `lucide-react`.)
- **`Button asChild`**: `Button` supports `asChild` (via `@radix-ui/react-slot`) for rendering as a router `<Link>` or `<a>` while merging button classes — e.g. `<Button asChild><Link to="/x">Go</Link></Button>`. Don't restyle `<Link>`/`<a>` as buttons by hand.
- **Exports (Fast Refresh)**: a `.tsx` file that exports a React component must export **only** components. Co-located constants, types, or helpers belong in a sibling `.ts` file (e.g. `business-identity.ts` next to `PublicLayout.tsx`). The `react-refresh/only-export-components` lint rule enforces this for HMR; violating it disables Fast Refresh on that file. Project lint runs with `--max-warnings 30`, so a single new warning can push the count to the threshold and force a follow-up fix — extract proactively.

### Testing Guidelines

- **Always** write tests for utilities and complex logic
- Test files should be named with `.test.ts` or `.test.tsx` suffix
- Place tests next to the files they test (colocation)
- Use Vitest's `describe` and `it` for test structure
- Coverage reports are generated in JSON format for CodeCov

Example test:

```typescript
import { describe, it, expect } from "vitest";
import { fromJsonApi } from "./jsonapi";

describe("fromJsonApi", () => {
  it("flattens resource with id and attributes", () => {
    const result = fromJsonApi({ id: "1", attributes: { name: "John" } });
    expect(result).toEqual({ id: "1", name: "John" });
  });
});
```

### NPM Scripts Reference

| Script                    | Description                            |
| ------------------------- | -------------------------------------- |
| `npm run dev`             | Start Vite dev server + watch types    |
| `npm run build`           | Production build                       |
| `npm run preview`         | Preview production build               |
| `npm run test`            | Run tests in watch mode                |
| `npm run test:run`        | Run tests once                         |
| `npm run test:coverage`   | Run tests with coverage                |
| `npm run typecheck`       | TypeScript type checking               |
| `npm run lint`            | ESLint check                           |
| `npm run lint:fix`        | ESLint auto-fix                        |
| `npm run format`          | Prettier format                        |
| `npm run format:check`    | Prettier check                         |
| `npm run ci`              | Full CI pipeline                       |
| `npm run generate-types`  | Generate types from OpenAPI            |
| `npm run storybook`       | Start Storybook dev server (port 6006) |
| `npm run build-storybook` | Build Storybook static output          |

### Development Workflow

1. **Start the Phoenix API first** (in another terminal):

   ```bash
   cd apps/platform && mix phx.server
   ```

2. **Start the React dev server**:

   ```bash
   cd apps/web && npm run dev
   ```

3. **Open browser** to `http://localhost:3000`

The dev server will:

- Serve React app on port 3000
- Proxy `/api/*` requests to `localhost:4000`
- Auto-reload on file changes
- Watch and regenerate types when backend changes

### Path Aliases

Use the `@/` alias for imports from `src/`:

```typescript
import { apiFetch } from "@/api/client";
import { cn } from "@/lib/utils";
import { HomePage } from "@/pages/Home";
```

### Environment Variables

- `.env.example` — Template for environment variables
- `.env` — Local environment (gitignored)
- `.env.local` — Local overrides (gitignored)

Currently no environment variables are required for basic setup (API is proxied through Vite).

### Common Pitfalls

1. **Type Generation**: Types are generated **offline** (no server required) — run `npm run generate-types` from `apps/web`
2. **Proxy Configuration**: API calls use `/api` prefix — don't include full URLs
3. **Credentials**: `credentials: "include"` is required for session cookies
4. **Tailwind v4**: Uses different PostCSS plugin (`@tailwindcss/postcss`) than v3
5. **ESLint**: The `coverage/` directory is ignored — don't lint generated files

## Cross-Cutting Concerns

### Authentication

The app uses OIDC authentication via Authentik:

- `GET /auth/user/authentik` — Initiate OIDC login (redirects to Authentik)
- `GET /api/me` — Get current user
- `POST /api/auth/logout` — Logout

The login page (`/login`) auto-redirects unauthenticated users to the OIDC endpoint.
On auth failure, the backend redirects to `/login?error=auth_failed`.
Session is managed via HTTP-only cookies set by Phoenix.

#### Dev Mode (No Authentik Required)

Dev-login bypass is **opt-in** — set `VITE_AUTH_MODE=dev` in `.env.local`. Without it, the app uses Authentik OIDC (the default).

- `POST /api/auth/dev-login` — Dev-only endpoint that creates `dev@fluxvale.com` and sets a session cookie
- The login page calls `devLogin` instead of redirecting to OIDC
- No Authentik instance needed

Dev-login is **opt-in** — set `VITE_AUTH_MODE=dev` in `.env.local`. Without it, the app uses Authentik OIDC (the default).

Logout flow: `POST /api/auth/logout` drops the Phoenix session, then the frontend
redirects to Authentik's application-specific end-session URL
(`/<app-slug>/end-session/`) to terminate the SSO session. The
`VITE_AUTHENTIK_BASE_URL` env var (default: `http://localhost:9000/application/o/fluxvale`)
must include the full OIDC application path (e.g.
`https://id.fluxvale.com/application/o/fluxvale-staging`). See
`src/api/auth-config.ts` for the URL helpers.

### Error Handling

Use `ApiError` for API-specific errors:

```typescript
import { apiFetch, ApiError } from "@/api/client";

try {
  const data = await apiFetch("/me");
} catch (error) {
  if (error instanceof ApiError) {
    // Handle specific HTTP error
    if (error.status === 401) {
      // Redirect to login
    }
  }
}
```

### Type Safety with OpenAPI

Types are auto-generated from the backend's OpenAPI spec. Generation is **offline** — no running server or database is needed (the spec is rendered from compiled Ash resources):

```bash
# Generate types offline (no server required)
cd apps/web && npm run generate-types
```

A CI staleness check (`.github/workflows/openapi-diff.yml` → `types-staleness` job) fails if the committed `types.ts` is out of date, so regenerate whenever a backend PR changes a public Ash attribute.

After generation, import types from `@/api/types`:

```typescript
import type { paths } from "@/api/types";
type User = paths["/api/me"]["get"]["responses"]["200"]["content"]["application/json"];
```

## Important Notes

- **Never** install packages at the monorepo root — always in `apps/web/`
- **Always** run linting and type checking before committing
- Test files should be co-located with source files
- Coverage reports are uploaded to CodeCov with the `web` flag

### Storybook

Storybook 10 (`@storybook/react-vite`) is the component sandbox for the FluxVale design system.

**Starting Storybook:**

```bash
cd apps/web && npm run storybook
```

Opens on port 6006 with hot reload. Use the toolbar theme toggle to preview light/dark mode.

**Writing stories:** Co-locate `*.stories.tsx` files next to components using CSF 3 format:

```typescript
import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "./Button";

const meta = {
  title: "Components/Button",
  component: Button,
} satisfies Meta<typeof Button>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Primary: Story = {
  args: { variant: "primary", children: "Click me" },
};
```

**Design Tokens story:** `src/components/ui/tokens.stories.tsx` renders the full color palette, type scale, and spacing/radius system. Use it as a living reference.

**Configuration:**

- `.storybook/main.ts` — framework, story glob, addons (`@storybook/addon-docs`, `@storybook/addon-themes`)
- `.storybook/preview.ts` — imports `@/index.css` (Tailwind + tokens apply to all stories), configures light/dark theme toggle via class strategy

## Issue Tracking — GitHub Issues + Projects

This project uses **GitHub Issues** for task tracking and the **FluxVale Projects board** (https://github.com/orgs/fluxvale/projects/1) as the at-a-glance view. See the root `AGENTS.md` for the full workflow; the essentials:

### Quick Reference

```bash
gh issue list --repo fluxvale/fluxvale --state open    # find available work
gh issue view <N>                                      # issue details + plan thread
gh issue create --title "..." --body-file <file>       # file new work
gh issue comment <N> --body "..."                      # update the thread
gh issue close <N>                                     # complete work (or "Fixes #N" in the PR)
```

### Rules

- **Every unit of work MUST have a GitHub issue** — create it before writing code; the PR closes it via `Fixes #N`
- Plans live in a **plan comment on the issue**, not in repo files (`docs/` is durable knowledge only)
- Do NOT use TodoWrite, TaskCreate, or markdown TODO lists for tracking
- Persistent knowledge belongs in `docs/` or `AGENTS.md`, not MEMORY.md files

## Session Completion

**When ending a work session**, you MUST complete ALL steps below. Work is NOT complete until `git push` succeeds.

**MANDATORY WORKFLOW:**

1. **File issues for remaining work** - Create issues for anything that needs follow-up
2. **Run quality gates** (if code changed) - Tests, linters, builds
3. **Update issue status** - Close finished work, update in-progress items
4. **PUSH TO REMOTE** - This is MANDATORY:
   ```bash
   git pull --rebase
   git push
   git status  # MUST show "up to date with origin"
   ```
5. **Clean up** - Clear stashes, prune remote branches
6. **Verify** - All changes committed AND pushed
7. **Hand off** - Provide context for next session

**CRITICAL RULES:**

- Work is NOT complete until `git push` succeeds
- NEVER stop before pushing - that leaves work stranded locally
- NEVER say "ready to push when you are" - YOU must push
- If push fails, resolve and retry until it succeeds
