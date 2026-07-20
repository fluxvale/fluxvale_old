---
name: review-elixir
description: Deep code review skill for Elixir language code. Checks for idiomatic patterns, OTP conventions, performance issues, security concerns, and testing practices. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to Elixir files that are not Phoenix-specific (e.g., domain logic, utilities, OTP processes). Called from quality-gate Step 9 for non-Phoenix Elixir changes.
---

# Elixir Code Review

This skill guides a focused, one-shot code review of Elixir language code changes. It covers pure Elixir patterns, OTP conventions, and general best practices. For Phoenix-specific code, use the `review-phoenix` skill. For Ash Framework code, use the `review-ash-framework` skill.

## When to Use

- When `apps/platform/lib/flux_vale/**` files change (domain logic, non-web layer)
- When `.ex` files change that are not in `lib/flux_vale_web/` or web-related
- When reviewing utilities, algorithms, or background job code

**Never use this skill for:** Phoenix controllers, LiveViews, HEEx templates, or web layer code (use `review-phoenix`).
**Never use this skill for:** Ash resources, domains, or extensions (use `review-ash-framework`).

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

9. **Pattern Matching**
   - Use pattern matching in function heads and `case` expressions
   - Prefer multiple function clauses over `if/else` when matching on data shape
   - Use guards (`when`) for simple preconditions

10. **Pipelines**
    - Use `|>` for chaining operations
    - Keep pipelines readable — extract to variables if >5 steps
    - Avoid nesting pipes inside function arguments
    ```elixir
    # GOOD
    data
    |> transform()
    |> filter()
    |> validate()

    # BAD
    validate(filter(transform(data)))
    ```

11. **Comprehensions**
    - Use `for` comprehensions over `Enum.map` when filtering and transforming together
    - Use `into:` for collecting into specific data structures
    ```elixir
    for item <- items, item.active?, into: %{} do
      {item.id, item.name}
    end
    ```

### OTP & Processes

1. **Supervision Trees**
   - Every process should be supervised
   - Check that `start_link` returns `{:ok, pid}` or `{:error, reason}`
   - Verify child specs are correct: `{Module, arg}` or `%{}` format
   - DynamicSupervisors need names: `{DynamicSupervisor, name: MyApp.MySup}`
   - Use `Task.async_stream/3` with `timeout: :infinity` for concurrent work

2. **GenServer Patterns**
   - Keep `handle_call` synchronous and `handle_cast` fire-and-forget
   - Use `handle_info` for monitoring messages and timeouts
   - Include proper `terminate/2` cleanup if stateful resources are held
   - Don't store large state in GenServer — use ETS or external storage

3. **Registry**
   - Use `Registry` for process discovery rather than custom maps
   - Ensure registry is started before dependent processes

4. **Tasks**
   - Use `Task.async/1` + `Task.await/1` for short-lived concurrent work
   - Use `Task.async_stream/3` for collections with back-pressure
   - Always pass `timeout: :infinity` to `Task.async_stream/3` unless you have specific timeout needs
   - Use `Task.yield_many/2` when waiting on multiple tasks

5. **Agents**
   - Use `Agent` for simple state storage, not for complex logic
   - Prefer `Agent.get_and_update/2` over separate get + update calls

6. **ETS**
   - Use `:public` or `:protected` access for read-heavy data
   - Always name ETS tables for debugging
   - Consider `:write_concurrency` for high-throughput tables

### Testing

1. **Process Testing**
   - Always use `start_supervised!/1` for processes in tests
   - Never use `Process.sleep/1` — use `Process.monitor/1` + `assert_receive {:DOWN, ...}`
   - Use `_ = :sys.get_state/1` to synchronize instead of sleeping

2. **ExUnit Best Practices**
   - Use `describe` blocks for grouping related tests
   - Name tests descriptively: `test "returns error when input is invalid"`
   - Use `setup` and `setup_all` for shared test fixtures
   - Use tags (`@tag :integration`) to selectively run tests

3. **Mocking**
   - This repo uses **`:mimic`** for mocking — `Mimic.copy/1` in `test/test_helper.exs` + `use Mimic` + `stub/3` / `expect/3`. Do **not** recommend `Mox`, `Bypass`, or "dependency injection / behaviour modules" instead; that contradicts the established pattern.
   - Mocking third-party modules the repo doesn't own (`Kubereq`, `Req`, `File`) is normal and expected here. Do **not** flag "never mock modules you don't own" — that rule does not apply to this codebase.
   - **Never recommend changing a `use Mimic` module's `async:` flag.** Mimic test modules are `async: true`; `async: false` breaks Mimic's per-process stub ownership (`ArgumentError: Stub cannot be called by the current process. Only the global owner is allowed.`). The `async: false` K8s Client test is a GenServer/Application-env test, *not* a Mimic test, and is not a general convention.

4. **Factories & Fixtures**
   - Use `ExMachina` or factory modules for test data
   - Keep factories simple — one per resource
   - Use traits for factory variants

### Error Handling

1. **Result Tuples**
   - Use `{:ok, result}` / `{:error, reason}` for operations that can fail
   - Don't return raw values when errors are possible
   - Pattern match on results explicitly, don't let errors bubble silently
   ```elixir
   # GOOD
   case fetch_user(id) do
     {:ok, user} -> process(user)
     {:error, :not_found} -> {:error, "User not found"}
   end

   # BAD
   user = fetch_user!(id)  # Crashes on error
   ```

2. **Exceptions**
   - Use exceptions for truly exceptional cases (programmer errors)
   - Use `raise` for unrecoverable errors in development
   - Use `throw` sparingly — prefer result tuples
   - Document which functions raise in `@doc`

3. **Defensive Programming**
   - Validate inputs at public API boundaries
   - Use `with` for multiple dependent operations
   - Don't silently swallow errors
   ```elixir
   with {:ok, user} <- fetch_user(id),
        {:ok, profile} <- fetch_profile(user),
        {:ok, settings} <- fetch_settings(user) do
     {:ok, %{user: user, profile: profile, settings: settings}}
   end
   ```

### Security

1. **Input Validation**
   - Validate ALL user input at the boundary
   - Use Ecto changesets for structured validation
   - Sanitize HTML if rendering user content

2. **Secrets Management**
   - Fail hard in production if required env vars missing:
     ```elixir
     case System.get_env("SECRET") do
       secret when is_binary(secret) and secret != "" -> secret
       _ -> if env() == :prod, do: raise("SECRET required"), else: fallback
     end
     ```
   - Never log secrets or tokens
   - Use `Application.fetch_env!/2` for required config

3. **Atom Safety**
   - Never call `String.to_atom/1` on user input
   - Use `String.to_existing_atom/1` if necessary
   - Prefer strings for external data

4. **SQL Injection**
   - Never interpolate user input into `fragment/1` or raw SQL
   - Use parameterized queries via Ecto

### Performance

1. **List Operations**
   - Prefer `Enum` over recursion for collection operations
   - Use `Stream` for large collections that don't need to be fully realized
   - Avoid `++` on large lists (O(n) concatenation) — use linked list prepending
   - Use `[head | tail]` for prepending, never `list ++ [item]` in loops

2. **Binary Operations**
   - Use `IO.iodata_to_binary/1` for efficient binary building
   - Prefer `iolist` over multiple concatenations
   - Use `IO.iodata_to_binary/1` for output, not intermediate steps

3. **Process Bottlenecks**
   - Don't do heavy work in `handle_call` (blocks caller)
   - Use `Task` or `GenServer.cast` for background work
   - Consider `GenServer.call/3` timeout for slow operations
   - Use `Task.async_stream` for parallel work with back-pressure

4. **ETS & State**
   - Use ETS for shared read-heavy state (not GenServer state)
   - Consider `:compressed` for large ETS tables
   - Use `persistent_term` for truly static configuration

5. **Recursion**
   - Ensure recursive functions have a clear base case
   - Use tail recursion when possible (TCO is guaranteed in Elixir)
   - Consider `Enum.reduce` over manual recursion for accumulation

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: apps/platform/lib/flux_vale/services/user_service.ex
LINE: 45
ISSUE: Using list concatenation in a loop (O(n^2))
SEVERITY: high
FIX:
  # Before
  Enum.reduce(items, [], fn item, acc ->
    acc ++ [process(item)]
  end)

  # After
  Enum.reduce(items, [], fn item, acc ->
    [process(item) | acc]
  end)
  |> Enum.reverse()
```

Severity levels:
- **critical**: Security vulnerability, data loss risk, or crash bug
- **high**: Logic error, significant performance issue, or breaking convention
- **medium**: Maintainability issue, minor performance concern, or missing edge case
- **low**: Style inconsistency, missing documentation, or nitpick

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when non-Phoenix Elixir files change:

```
Task: Review the following Elixir diff using the review-elixir skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Elixir code
```
