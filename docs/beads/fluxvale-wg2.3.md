# beads Task: wg2.3 — Integrate FlagSmith with React SPA

## Goal
Integrate feature flags into the React frontend so UI can conditionally render based on flag state from the Phoenix API.

## Context
Part of epic fluxvale-wg2 (Transition to trunk-based development with FlagSmith).

## Decisions

- **Custom hook** (not FlagSmith React SDK) — simpler, one less dependency
- **Fetch at app boot** — call `GET /api/features` once when app loads
- **React Context** — make flags available throughout the app

## Implementation Plan

1. **Feature flags context** (`src/contexts/FeatureFlagsContext.tsx`)
   - Provider wraps the app
   - Stores flag state
   - Exposes `flags` object
   
2. **Custom hook** (`src/hooks/useFeatureFlag.ts`)
   - `useFeatureFlag("new_dashboard")` → returns boolean
   - Reads from context
   
3. **App boot integration** (`src/main.tsx`)
   - Fetch `/api/features` before rendering
   - Handle loading state
   - Handle error state (default to false if API fails)
   
4. **Example usage**
   ```tsx
   function Dashboard() {
     const showNewDashboard = useFeatureFlag("new_dashboard");
     return showNewDashboard ? <NewDashboard /> : <OldDashboard />;
   }
   ```

## Validation

- [ ] React fetches flags at app boot
- [ ] `useFeatureFlag` hook returns correct boolean
- [ ] UI conditionally renders based on flag state
- [ ] Flags update on page refresh
- [ ] Graceful fallback if API fails (flags default to false)
- [ ] Tests for feature flag hook

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** PR #
- **Outcome:** 
