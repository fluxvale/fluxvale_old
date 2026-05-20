---
name: review-elixir-phoenix
description: Deep code review skill for Elixir and Phoenix code. Checks for idiomatic patterns, performance issues, security concerns, Phoenix-specific conventions, and Ash integration points. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to apps/platform/ or any Elixir/Phoenix code. Called from quality-gate Step 9 when Platform files changed.
---

# Elixir / Phoenix Code Review

This skill guides a focused, one-shot code review of Elixir and Phoenix code changes. It is designed to be invoked as a subagent task from the quality-gate skill (Step 9) when `apps/platform/**` files change.

## When to Use

- When `apps/platform/**` files are in the PR diff
- When Elixir code changes are detected in any part of the repo
- When reviewing Ash resources, Ecto migrations, LiveViews, or Phoenix controllers

**Never use this skill for:** TypeScript, React, Ansible, Kubernetes, or other non-Elixir code.

## Review Checklist

### Language & Idioms

1. **Immutability & Rebinding**
   - Check that `if/else/case/cond` results are rebound to a variable, not mutated inside the block
   - Example fix:
     ```elixir
     # BAD
     if connected?(socket) do
       socket = assign(socket, :val, val)
     end

     # GOOD
     socket =
       if connected?(socket) do
         assign(socket, :val, val)
       end
     ```

2. **List Access**
   - Never use index-based access syntax on lists (`mylist[i]`)
   - Always use `Enum.at/2`, pattern matching, or `List` module functions

3. **Atom Safety**
   - Never call `String.to_atom/1` on user input (memory leak / DoS risk)
   - Use `String.to_existing_atom/1` if atoms are necessary, or prefer strings

4. **Predicate Naming**
   - Predicate functions should end with `?`, not start with `is_`
   - `is_thing` should be reserved for guard macros

5. **Date/Time**
   - Prefer built-in `Date`, `Time`, `DateTime`, `Calendar` over external deps
   - Only add `date_time_parser` if parsing is needed

6. **Module Organization**
   - Never nest multiple modules in the same file (causes cyclic dependencies)
   - One module per file, filename matches module name

7. **Struct Access**
   - Never use `changeset[:field]` or `map[:field]` on structs (no Access behaviour)
   - Use `my_struct.field` or `Ecto.Changeset.get_field/2`

8. **String Concatenation**
   - Prefer string interpolation over concatenation for readability
   - Use `Enum.join/2` for joining collections

### Phoenix-Specific

1. **Router & Scoping**
   - Verify `scope` aliases are used correctly (don't double-alias)
   - Remember `scope "/admin", AppWeb.Admin do` makes `live "/users", UserLive` point to `AppWeb.Admin.UserLive`
   - Never create manual `alias` for route definitions inside a scope

2. **Templates (HEEx)**
   - Always use `~H` or `.html.heex`, never `~E`
   - Always use `Phoenix.Component.form/1` and `inputs_for/1`, never `Phoenix.HTML.form_for`
   - Always use `to_form/2` and access via `@form[:field]`
   - Always add unique DOM IDs to testable elements (`id="product-form"`)
   - Never use `else if` / `elsif` — use `cond` or `case`
   - Use `{...}` for attribute interpolation, `<%= %>` for block constructs in tag bodies
   - Always use list syntax for multiple classes: `class={["px-2", @flag && "py-5"}`
   - Use `<%!-- comment --%>` for HEEx comments
   - Use `<%= for item <- @collection do %>` never `<% Enum.each %>`
   - For literal curly braces in code blocks, use `phx-no-curly-interpolation`

3. **LiveView**
   - Never use deprecated `live_redirect` / `live_patch` — use `<.link navigate={}>` / `<.link patch={}>`
   - Avoid LiveComponents unless specifically needed
   - LiveViews named with `Live` suffix: `WeatherLive`
   - **Always use streams for collections** — never assign lists directly
     ```elixir
     stream(socket, :messages, messages, reset: true)
     ```
   - Streams are not enumerable — refetch and reset instead of filtering
   - For empty states, use `only:block` Tailwind trick or track separately
   - When updating streamed items, re-stream with `stream_insert`
   - Never use `phx-update="append"` or `phx-update="prepend"`
   - `phx-hook` requires unique DOM id AND `phx-update="ignore"` if JS manages DOM
   - Colocated hooks: use `<script :type={Phoenix.LiveView.ColocatedHook}>` with `.Name` prefix
   - External hooks: define in `assets/js/`, pass to `LiveSocket` constructor
   - Always rebind socket on `push_event/3`: `socket = push_event(socket, "event", data)`

4. **Layouts**
   - Always begin LiveView templates with `<Layouts.app flash={@flash} ...>`
   - `Layouts` is aliased in `my_app_web.ex`, no need to alias again
   - `<.flash_group>` belongs ONLY in `layouts.ex`, forbidden elsewhere

5. **Components**
   - Always use `<.icon name="hero-x-mark" class="w-5 h-5"/>` for icons
   - Never use `Heroicons` modules directly
   - Always use `<.input>` from `core_components.ex` when available
   - Custom classes on `<.input>` fully replace defaults (no inheritance)

### Ash Framework Integration

1. **Resource Actions**
   - Verify action names follow project conventions
   - Check that `read`, `create`, `update`, `destroy` actions have proper policies
   - Ensure relationships have `source_attribute` and `destination_attribute` defined

2. **Policies & Authorization**
   - Every resource must have policies (no unprotected resources)
   - Check actor-based policies use `actor_attribute_equals` or `always` correctly
   - Verify sensitive actions (delete, update) have stricter policies

3. **Calculations & Aggregates**
   - Prefer calculations over complex query logic
   - Ensure aggregates have proper `filter` definitions
   - Check that `load` requirements are documented

4. **Changesets**
   - Use `Ash.Changeset.for_create/3` and `for_update/3` rather than manual changeset building
   - Verify `change` modules implement `init/1` and `change/3`
   - Check `on_action` and `after_action` callbacks have proper error handling

### Ecto & Database

1. **Migrations**
   - Always add indexes on foreign keys: `create index(:tokens, [:subject])`
   - Always add unique indexes on lookup fields: `create unique_index(:users, [:email])`
   - Use `citext` for case-insensitive fields (email)
   - Include both migration file AND resource snapshot in commits

2. **Queries**
   - Prefer `Repo.one/1` + pattern matching over `Repo.one!/1` for controlled error handling
   - Use `Repo.transaction/1` for multi-step operations
   - Check for N+1 query patterns — use preloading or Ash calculations

3. **Schema Design**
   - Use `primary_key: false` when custom PKs are defined
   - Add `timestamps()` unless there's a specific reason not to
   - Use proper field types (`:string`, `:integer`, `:uuid`, `:map`, etc.)

### OTP & Processes

1. **Supervision**
   - Check that `start_link` returns `{:ok, pid}` or `{:error, reason}`
   - Verify child specs are correct: `{Module, arg}` or `%{}` format
   - DynamicSupervisors need names: `{DynamicSupervisor, name: MyApp.MySup}`
   - Use `Task.async_stream/3` with `timeout: :infinity` for concurrent work

2. **GenServer Patterns**
   - Keep `handle_call` synchronous and `handle_cast` fire-and-forget
   - Use `handle_info` for monitoring messages and timeouts
   - Include proper `terminate/2` cleanup if stateful resources are held

3. **Registry**
   - Use `Registry` for process discovery rather than custom maps
   - Ensure registry is started before dependent processes

### Testing

1. **Process Testing**
   - Always use `start_supervised!/1` for processes in tests
   - Never use `Process.sleep/1` — use `Process.monitor/1` + `assert_receive {:DOWN, ...}`
   - Use `_ = :sys.get_state/1` to synchronize instead of sleeping

2. **LiveView Tests**
   - Use `Phoenix.LiveViewTest` and `LazyHTML` for assertions
   - Reference DOM IDs from templates in tests: `element(view, "#my-form")`
   - Never test raw HTML text — test element presence
   - Use `render_submit/2` and `render_change/2` for form tests

3. **Session Tests**
   - Initialize test sessions: `Phoenix.ConnTest.init_test_session(conn, %{})`
   - Set session data: `Plug.Conn.put_session(conn, :user_id, user.id)`
   - Extract tokens from emails with regex for magic link tests

### Security

1. **Sessions**
   - Always use `configure_session(renew: true)` when creating sessions (prevents fixation)
   - Set session options with `secure: true` in production

2. **Secrets**
   - Fail hard in production if required env vars missing:
     ```elixir
     case System.get_env("SECRET") do
       secret when is_binary(secret) and secret != "" -> secret
       _ -> if env() == :prod, do: raise("SECRET required"), else: fallback
     end
     ```

3. **Email Enumeration**
   - Return identical responses regardless of user existence
   - 200 OK with generic message for all auth requests

4. **Input Validation**
   - Validate ALL user input at the boundary (controller/LiveView)
   - Use Ecto changesets or Ash changes for validation
   - Sanitize HTML if rendering user content

5. **SQL Injection**
   - Never interpolate user input into `fragment/1` or raw SQL
   - Use parameterized queries via Ecto

### Performance

1. **List Operations**
   - Prefer `Enum` over recursion for collection operations
   - Use `Stream` for large collections that don't need to be fully realized
   - Avoid `++` on large lists (O(n) concatenation) — use linked list prepending

2. **Binary Operations**
   - Use `IO.iodata_to_binary/1` for efficient binary building
   - Prefer `iolist` over multiple concatenations

3. **Process Bottlenecks**
   - Don't do heavy work in `handle_call` (blocks caller)
   - Use `Task` or `GenServer.cast` for background work
   - Consider `GenServer.call/3` timeout for slow operations

4. **Database**
   - Check for missing indexes on frequently queried columns
   - Use `select/2` to limit returned fields when full records aren't needed
   - Consider query caching for expensive repeated queries

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: apps/platform/lib/flux_vale_web/live/user_live.ex
LINE: 45
ISSUE: List assigned directly instead of using streams
SEVERITY: medium
FIX:
  # Before
  assign(socket, :messages, messages)

  # After
  socket
  |> stream(:messages, messages, reset: true)
  |> assign(:messages_empty?, messages == [])
```

Severity levels:
- **critical**: Security vulnerability, data loss risk, or crash bug
- **high**: Logic error, significant performance issue, or breaking convention
- **medium**: Maintainability issue, minor performance concern, or missing edge case
- **low**: Style inconsistency, missing documentation, or nitpick

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `apps/platform/**` files change:

```
Task: Review the following Elixir/Phoenix diff using the review-elixir-phoenix skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Elixir code
```
