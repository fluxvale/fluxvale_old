---
name: review-typescript-react-vite
description: Deep code review skill for TypeScript, React 19, and Vite frontend code. Checks for type safety, React patterns, TanStack Query usage, Tailwind conventions, and testing practices.
when_to_use: Activate when reviewing changes to apps/web/ or any TypeScript/React code. Called from quality-gate Step 9 when Web files changed.
---

# TypeScript / React / Vite Code Review

This skill guides a focused, one-shot code review of TypeScript, React, and Vite frontend code changes. It is designed to be invoked as a subagent task from the quality-gate skill (Step 9) when `apps/web/**` files change.

## When to Use

- When `apps/web/**` files are in the PR diff
- When TypeScript, React components, hooks, or API client code changes
- When Tailwind CSS classes, Vite config, or test files are modified

**Never use this skill for:** Elixir, Phoenix, Ash, Ansible, or infrastructure code.

## Review Checklist

### TypeScript

1. **Type Safety**
   - Never use `any` — use `unknown` with type guards or proper generics
   - Function parameters and return types should be explicit where inference is unclear
   - Use `interface` over `type` for object shapes that may be extended
   - Generic constraints should be proper and descriptive
   - Check for missing `null` / `undefined` handling in type unions
   - Example fix:
     ```typescript
     // BAD
     function processData(data: any) { ... }

     // GOOD
     function processData<T extends Record<string, unknown>>(data: T) { ... }
     ```

2. **Type Imports**
   - Use `import type` for type-only imports (enables tree-shaking)
   - Never import values just for their types
   ```typescript
   import type { User } from "@/api/types";
   ```

3. **Null Safety**
   - Check for optional chaining (`?.`) where nullable values are accessed
   - Use nullish coalescing (`??`) instead of `||` for default values
   - Guard against `undefined` in array operations
   ```typescript
   // BAD
   const name = user.name || "Anonymous";

   // GOOD
   const name = user.name ?? "Anonymous";
   ```

4. **OpenAPI Types**
   - Verify auto-generated types from `npm run generate-types` are used
   - Check that API response types are imported from `@/api/types`
   - Never manually define types that already exist in the OpenAPI spec
   ```typescript
   import type { paths } from "@/api/types";
   type User = paths["/api/me"]["get"]["responses"]["200"]["content"]["application/json"];
   ```

### React

1. **Component Structure**
   - Always use functional components — never class components
   - Component files named in PascalCase: `HomePage.tsx`, `UserCard.tsx`
   - Props should have explicit types (interface or type alias)
   - Destructure props in the function signature
   ```typescript
   // GOOD
   interface UserCardProps {
     user: User;
     onDelete: (id: string) => void;
   }

   export function UserCard({ user, onDelete }: UserCardProps) {
     return <div>...</div>;
   }
   ```

2. **Hooks**
   - Follow Rules of Hooks: only call at top level, only in React functions
   - Custom hooks named with `use` prefix: `useUser`, `usePodList`
   - Place custom hooks in `src/hooks/` when created
   - Check dependency arrays in `useEffect`, `useCallback`, `useMemo`
   - Never leave stale dependencies that cause stale closures
   ```typescript
   // BAD
   useEffect(() => {
     fetchData(userId);
   }, []); // Missing dependency: userId

   // GOOD
   useEffect(() => {
     fetchData(userId);
   }, [userId]);
   ```

3. **State Management**
   - Use `useState` for local component state
   - Use `useReducer` for complex state logic
   - Lift state up only when necessary
   - Prefer URL state for shareable/filterable views (React Router)

4. **Event Handlers**
   - Use `useCallback` for event handlers passed to child components (to prevent re-renders)
   - Type event handlers properly: `(e: React.FormEvent) => void`
   - Prevent default form submission properly
   ```typescript
   const handleSubmit = useCallback((e: React.FormEvent) => {
     e.preventDefault();
     submitForm();
   }, [submitForm]);
   ```

5. **JSX Patterns**
   - Use fragments (`<>...</>`) instead of unnecessary wrapper `div`s
   - Keep JSX readable — extract complex expressions to variables or components
   - Use `key` prop correctly on list items (stable IDs, not array indices)

6. **Form + Select Constraint Checking**
   - When programmatically setting values on `Select`/dropdown components backed by **fixed option lists** (e.g. Radix Select with discrete values like `[128, 256, 512, 1024]`), verify the value falls within the available options.
   - Values outside the option set render **blank** — the trigger shows no text, the user can't see or change the hidden value, and the form silently holds an invisible value.
   - Check any `setValue` / `field.onChange` / `onChange` that writes a data-sourced value (API response, default, prefill) into a fixed-option field. Snap to the nearest valid option or relax the UI to a free-form input.
   ```typescript
   // BAD: default_memory_mb=768 is not in [128, 256, 512, 1024, 2048] → blank Select
   setValue("memory_mb", latest.default_memory_mb);

   // GOOD: snap to the nearest valid option
   const nearest = (opts: number[], v: number) =>
     opts.reduce((p, c) => (Math.abs(c - v) < Math.abs(p - v) ? c : p));
   setValue("memory_mb", nearest(memoryOptions, latest.default_memory_mb));
   ```
   - Also check: can the user **clear** a `Select` once set? Radix Select has no built-in clear — add a "None" / placeholder `SelectItem` with `value=""` if clearing should be possible.
   ```typescript
   // BAD
   {items.map((item, index) => <div key={index}>...</div>)}

   // GOOD
   {items.map((item) => <div key={item.id}>...</div>)}
   ```

### API Client & Data Fetching

1. **TanStack Query**
   - Always use the shared `queryClient` from `src/lib/query-client.ts`
   - Define query keys as constants for cache invalidation
   - Use `staleTime` and `gcTime` for caching strategies
   - Handle loading and error states explicitly
   - Query hooks should be co-located with features
   ```typescript
   const QUERY_KEYS = {
     user: ["user"],
     pods: ["pods"],
   };

   function useUser() {
     return useQuery({
       queryKey: QUERY_KEYS.user,
       queryFn: () => apiFetch("/api/me"),
       staleTime: 5 * 60 * 1000,
     });
   }
   ```

2. **API Client Conventions**
   - Always include `credentials: "include"` for session cookie support
   - Use `apiFetch<T>()` for type-safe API calls
   - Handle errors with `ApiError` class and status codes
   - Never hardcode API URLs — use the `/api` prefix (proxied by Vite)
   ```typescript
   // GOOD
   const data = await apiFetch<User>("/api/me");

   // BAD
   const data = await fetch("http://localhost:4000/api/me");
   ```

3. **JSON:API Transformation**
   - Use `fromJsonApi` to flatten JSON:API responses
   - Use `withRelationships` for relationship side-loading
   - Transform data at the API layer, not in components
   ```typescript
   import { fromJsonApi, withRelationships } from "@/api/jsonapi";

   const user = fromJsonApi(response.data);
   const userWithCompany = withRelationships(response.data);
   ```

4. **Mutations**
   - Use `useMutation` for POST/PUT/PATCH/DELETE operations
   - Invalidate related queries on success
   - Handle optimistic updates carefully with rollback on error
   ```typescript
   const mutation = useMutation({
     mutationFn: createPod,
     onSuccess: () => {
       queryClient.invalidateQueries({ queryKey: QUERY_KEYS.pods });
     },
   });
   ```

### Tailwind CSS

1. **Utility Classes**
   - Never use `@apply` — use utility classes directly in JSX
   - Use the `cn()` utility for conditional class merging
   - Keep class strings manageable — extract to constants if >5 classes
   ```typescript
   import { cn } from "@/lib/utils";

   <button className={cn(
     "px-4 py-2 rounded-lg font-medium",
     isActive && "bg-blue-600 text-white",
     isDisabled && "opacity-50 cursor-not-allowed",
     className
   )}>
   ```

2. **Responsive Design**
   - Use responsive prefixes (`sm:`, `md:`, `lg:`) for layout changes
   - Mobile-first approach: base styles for mobile, enhance for larger screens
   - Test responsive behavior in browser dev tools

3. **Tailwind v4 Specifics**
   - Uses `@import "tailwindcss"` syntax in CSS (no tailwind.config.js)
   - Uses `@tailwindcss/postcss` plugin
   - Don't modify postcss.config.js unless necessary

### Testing

1. **Test Structure**
   - Co-locate tests with source files: `Component.test.tsx` next to `Component.tsx`
   - Use `describe` and `it` for test organization
   - Name tests descriptively: `it("renders user name when provided")`

2. **Mocking**
   - Mock API calls at the `apiFetch` level, not global `fetch`
   - Use MSW (Mock Service Worker) if installed, otherwise mock the client module
   - Reset mocks between tests
   - **Don't silence the type checker to make a mock compile.** A wholesale cast like `… as ReturnType<typeof hooks.useX>` (or `as unknown as ReturnType<…>`) on a mock object tells TypeScript nothing and hides real drift between the mock and the real hook's return type — making `typecheck`/`typecheck:tests` green without the mock actually being verified. This defeats the purpose of the gate.
     - Prefer the **typed mock factories** `createMockQuery` / `createMockMutation` in `src/test/utils.tsx`. They hold the single legitimate internal `as` escape hatch for TanStack Query's discriminated-union result types, and their `overrides` parameter IS type-checked — typos and wrong-shaped values get caught at the call site.
     - A **narrow value cast** (e.g. `someString as unknown as Error` to exercise a defensive fallback branch the type system considers unreachable) is acceptable when justified by a comment. The smell is specifically *wholesale object casts that bypass typing the whole mock*.
     ```typescript
     // BAD — silences the checker; nothing verifies the mock matches useDeployPod's return type
     vi.mocked(hooks.useDeployPod).mockReturnValue({
       mutateAsync: mockDeploy, isPending: false, /* …hand-rolled… */
     } as unknown as ReturnType<typeof hooks.useDeployPod>);

     // GOOD — factory return type matches the hook; override is type-checked
     vi.mocked(hooks.useDeployPod).mockReturnValue(
       createMockMutation<{ data: JsonApiPod }, Error, string>({ mutateAsync: mockDeploy })
     );
     ```

3. **Coverage**
   - Test utilities and complex logic thoroughly
   - Don't test simple prop passing (no value)
   - Focus on user-visible behavior and edge cases

### Vite & Build

1. **Configuration**
   - Proxy `/api/*` to Phoenix backend in `vite.config.ts`
   - Path aliases (`@/`) should resolve to `src/`
   - Don't modify build config without clear reason

2. **Dependencies**
   - Never install packages at monorepo root — always in `apps/web/`
   - Pin major dependencies to avoid breaking changes
   - Remove unused dependencies promptly

3. **Environment Variables**
   - Use `.env` files for configuration (not hardcoded values)
   - Prefix with `VITE_` for client-side env vars
   - Don't commit secrets to `.env.example`

### Performance

1. **Rendering**
   - Use `React.memo` for expensive pure components
   - Use `useMemo` for expensive computations
   - Use `useCallback` for stable references passed to children
   - Avoid premature optimization — profile first

2. **Bundle Size**
   - Import only needed functions from libraries (tree-shaking)
   - Use dynamic imports for heavy components (`React.lazy`)
   - Check bundle size with `npm run build` output

3. **Images & Assets**
   - Optimize images before adding to `public/`
   - Use `loading="lazy"` for below-the-fold images
   - Use responsive images with `srcset` when appropriate

### Accessibility

1. **Semantic HTML**
   - Use proper heading hierarchy (`h1` → `h2` → `h3`)
   - Use `<button>` for clickable actions, not `<div>`
   - Include `alt` text for images
   - Use `<label>` with `htmlFor` for form inputs

2. **ARIA**
   - Add `aria-label` for icon-only buttons
   - Use `aria-expanded` for collapsible sections
   - Ensure interactive elements are keyboard accessible
   - Test with screen reader if possible

3. **Focus Management**
   - Visible focus indicators (don't remove outline without replacement)
   - Trap focus in modals
   - Return focus after modal close

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: apps/web/src/components/UserCard.tsx
LINE: 23
ISSUE: Missing key prop in list rendering
SEVERITY: high
FIX:
  // Before
  {users.map((user, index) => (
    <div>...</div>
  ))}

  // After
  {users.map((user) => (
    <div key={user.id}>...</div>
  ))}
```

Severity levels:
- **critical**: Security vulnerability (XSS, CSRF, auth bypass), data exposure
- **high**: Type safety violation, missing error handling, broken React patterns
- **medium**: Missing tests, suboptimal hook usage, accessibility issue
- **low**: Style inconsistency, missing JSDoc, unused import

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `apps/web/**` files change:

```
Task: Review the following TypeScript/React diff using the review-typescript-react-vite skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this React component
```
