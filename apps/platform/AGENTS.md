This is a web application written using the Phoenix web framework.

## Project guidelines

- Use `mix precommit` alias when you are done with all changes and fix any pending issues
- Use the already included and available `:req` (`Req`) library for HTTP requests, **avoid** `:httpoison`, `:tesla`, and `:httpc`. Req is included by default and is the preferred HTTP client for Phoenix apps
- **Prefer Ash extensions.** This project is Ash-first. When adding a dependency, check Hex for an `ash_*` companion (`ash_oban`, `ash_state_machine`, `ash_archival`, `ash_money`, etc.) and prefer it in Decisions — the Ash integration gives you declarative triggers/actions/policies instead of hand-rolled glue. (Concrete miss: ozu.2 was planned with raw Oban before the engineer flagged `ash_oban`.)
- **AshOban triggers for background work.** The Pod resource uses AshOban (`extensions: [AshOban]`) for the background deploy job. The pattern: a user-facing action flips status + calls `change {AshOban.Changes.RunObanTrigger, trigger: :name}`, and the trigger's `action` does the work. Always add a `bypass AshOban.Checks.AshObanInteraction` policy so trigger-fired actions bypass normal authorization (no actor in background context). Set `scheduler_cron false` for event-driven (one-shot) triggers; use the default cron for periodic sweeps. Always set `worker_module_name`/`scheduler_module_name` to avoid dangling jobs. Oban test mode is `:inline` (jobs run synchronously), so trigger actions execute during after_action — re-fetch the record to observe post-trigger state.

### Pod lifecycle (fluxvale-ozu)

The Pod `status` enum is the single source of truth for readiness: `:pending | :deploying | :starting | :running | :stopped | :error | :deleting`. Four AshOban triggers on the Pod resource coordinate the lifecycle (all bypass `AshOban.Checks.AshObanInteraction` since they run without an actor):

- **`:deploy`** — one-shot (`scheduler_cron false`), enqueued by the user-facing `deploy`/`start` actions via `change {AshOban.Changes.RunObanTrigger, trigger: :deploy}`. Performs the full K8s orchestration (namespace → PVC → secret → deployment → service → ingress) and lands the pod in `:starting` on success or `:error` on failure. The HTTP request returns immediately at `:deploying`; the job is the only writer of `:starting`.
- **`:reconcile_status`** — periodic (`scheduler_cron "* * * * *"`, queue `:reconciler`), runs once per minute per pod in `:deploying | :starting | :running`. Mirrors real Deployment readiness into `status`: promotes `:starting → :running` once `readyReplicas >= replicas`, demotes to `:error` on `ReplicaFailure`/`ProgressDeadlineExceeded`, and time-outs stuck-`:deploying` pods whose `deployed_at` is older than `:deploy_stale_timeout_seconds` (default 300s). **This is the single writer of `:running`** — no deploy/start action flips straight to `:running`. Transient readyReplicas drops do not demote `:running` (avoid status churn); only explicit failure conditions leave the state.
- **`:settle_usage`** — periodic (`scheduler_cron "*/15 * * * *"`, queue `:metering`), metering only — does not affect `status`.
- **`:teardown`** — one-shot (`scheduler_cron false`, queue `:deployments`), enqueued by the user-facing `:delete` action (HTTP `DELETE /pods/:id`, a generic action because the row must survive teardown) via `AshOban.run_trigger/2`. Deployed pods flip to `:deleting`, then the trigger runs `:perform_teardown` → `perform_k8s_teardown/1` which tears down K8s resources (idempotent) and hard-deletes the row on success. On transient K8s failure the action returns an error so Oban retries (status stays `:deleting`); the `on_error :mark_teardown_error` handler flips to `:error` once retries exhaust. Never-deployed pods (no namespace) are hard-deleted synchronously by the `:delete` action (no trigger). `:deleting` is reachable from any state.

The state machine (`pod/status_transition.ex`) permits `:error` and `:deleting` from any state; `:running → :starting` is intentionally **not** allowed (would churn on transient blips). `deploy`/`start` both land in `:starting` — never `:running` — so the reconciler is the gate that confirms real readiness. Frontend polling (`apps/web/src/api/hooks.ts`) treats `:starting` and `:deleting` as transitional and keeps polling past apply-ack until `:running` (or the row vanishes for `:deleting`).

### LiveView layout contract (#387 era)

Live pages live in `lib/flux_vale_web/live/`. A `live_session` layout
(`layout: {FluxValeWeb.Layouts, :public}`) is **called directly by LiveView's
Renderer with the view's content as `@inner_content`** — it is NOT a HEEx
component call, so `slot :inner_block` / `attr` declarations do not apply
(no defaults, no validation): read `@inner_content` (and note `@flash` is
present only because `fetch_live_flash` assigns it). The phx.new scaffold's
`Layouts.app` uses `render_slot(@inner_block)` — that form works when
invoked from HEEx (`<Layouts.app>`), but was never exercised as a live
layout in this repo and KeyErrors if you copy it for a `live_session`
layout. (Found porting the public layout, #387 PR 1.)

### Phoenix v1.8 guidelines

- **Always** begin your LiveView templates with `<Layouts.app flash={@flash} ...>` which wraps all inner content
- The `MyAppWeb.Layouts` module is aliased in the `my_app_web.ex` file, so you can use it without needing to alias it again
- Anytime you run into errors with no `current_scope` assign:
  - You failed to follow the Authenticated Routes guidelines, or you failed to pass `current_scope` to `<Layouts.app>`
  - **Always** fix the `current_scope` error by moving your routes to the proper `live_session` and ensure you pass `current_scope` as needed
- Phoenix v1.8 moved the `<.flash_group>` component to the `Layouts` module. You are **forbidden** from calling `<.flash_group>` outside of the `layouts.ex` module
- Out of the box, `core_components.ex` imports an `<.icon name="hero-x-mark" class="w-5 h-5"/>` component for for hero icons. **Always** use the `<.icon>` component for icons, **never** use `Heroicons` modules or similar
- **Always** use the imported `<.input>` component for form inputs from `core_components.ex` when available. `<.input>` is imported and using it will save steps and prevent errors
- If you override the default input classes (`<.input class="myclass px-2 py-1 rounded-lg">)`) class with your own values, no default classes are inherited, so your
custom classes must fully style the input

### JS and CSS guidelines

- **Use Tailwind CSS classes and custom CSS rules** to create polished, responsive, and visually stunning interfaces.
- Tailwindcss v4 **no longer needs a tailwind.config.js** and uses a new import syntax in `app.css`:

      @import "tailwindcss" source(none);
      @source "../css";
      @source "../js";
      @source "../../lib/my_app_web";

- **Always use and maintain this import syntax** in the app.css file for projects generated with `phx.new`
- **Never** use `@apply` when writing raw css
- **Always** manually write your own tailwind-based components instead of using daisyUI for a unique, world-class design
- Out of the box **only the app.js and app.css bundles are supported**
  - You cannot reference an external vendor'd script `src` or link `href` in the layouts
  - You must import the vendor deps into app.js and app.css to use them
  - **Never write inline <script>custom js</script> tags within templates**

### UI/UX & design guidelines

- **Produce world-class UI designs** with a focus on usability, aesthetics, and modern design principles
- Implement **subtle micro-interactions** (e.g., button hover effects, and smooth transitions)
- Ensure **clean typography, spacing, and layout balance** for a refined, premium look
- Focus on **delightful details** like hover effects, loading states, and smooth page transitions


<!-- usage-rules-start -->

<!-- phoenix:elixir-start -->
## Elixir guidelines

- Elixir lists **do not support index based access via the access syntax**

  **Never do this (invalid)**:

      i = 0
      mylist = ["blue", "green"]
      mylist[i]

  Instead, **always** use `Enum.at`, pattern matching, or `List` for index based list access, ie:

      i = 0
      mylist = ["blue", "green"]
      Enum.at(mylist, i)

- Elixir variables are immutable, but can be rebound, so for block expressions like `if`, `case`, `cond`, etc
  you *must* bind the result of the expression to a variable if you want to use it and you CANNOT rebind the result inside the expression, ie:

      # INVALID: we are rebinding inside the `if` and the result never gets assigned
      if connected?(socket) do
        socket = assign(socket, :val, val)
      end

      # VALID: we rebind the result of the `if` to a new variable
      socket =
        if connected?(socket) do
          assign(socket, :val, val)
        end

- **Never** nest multiple modules in the same file as it can cause cyclic dependencies and compilation errors
- **Never** use map access syntax (`changeset[:field]`) on structs as they do not implement the Access behaviour by default. For regular structs, you **must** access the fields directly, such as `my_struct.field` or use higher level APIs that are available on the struct if they exist, `Ecto.Changeset.get_field/2` for changesets
- Elixir's standard library has everything necessary for date and time manipulation. Familiarize yourself with the common `Time`, `Date`, `DateTime`, and `Calendar` interfaces by accessing their documentation as necessary. **Never** install additional dependencies unless asked or for date/time parsing (which you can use the `date_time_parser` package)
- Don't use `String.to_atom/1` on user input (memory leak risk)
- Predicate function names should not start with `is_` and should end in a question mark. Names like `is_thing` should be reserved for guards
- Elixir's builtin OTP primitives like `DynamicSupervisor` and `Registry`, require names in the child spec, such as `{DynamicSupervisor, name: MyApp.MyDynamicSup}`, then you can use `DynamicSupervisor.start_child(MyApp.MyDynamicSup, child_spec)`
- Use `Task.async_stream(collection, callback, options)` for concurrent enumeration with back-pressure. The majority of times you will want to pass `timeout: :infinity` as option

## Mix guidelines

- Read the docs and options before using tasks (by using `mix help task_name`)
- To debug test failures, run tests in a specific file with `mix test test/my_test.exs` or run all previously failed tests with `mix test --failed`
- `mix deps.clean --all` is **almost never needed**. **Avoid** using it unless you have good reason

## Test guidelines

- **Always use `start_supervised!/1`** to start processes in tests as it guarantees cleanup between tests
- **Avoid** `Process.sleep/1` and `Process.alive?/1` in tests
  - Instead of sleeping to wait for a process to finish, **always** use `Process.monitor/1` and assert on the DOWN message:

      ref = Process.monitor(pid)
      assert_receive {:DOWN, ^ref, :process, ^pid, :normal}

   - Instead of sleeping to synchronize before the next call, **always** use `_ = :sys.get_state/1` to ensure the process has handled prior messages

### Session-based Authentication Testing

When testing controllers that use session-based authentication:

1. **Initialize test sessions in ConnCase setup**:

        setup tags do
          FluxVale.DataCase.setup_sandbox(tags)
          conn = Phoenix.ConnTest.build_conn()
          # Initialize session for authentication tests
          conn = Phoenix.ConnTest.init_test_session(conn, %{})
          {:ok, conn: conn}
        end

2. **Set session for authenticated requests**:

        conn = Plug.Conn.put_session(conn, :user_id, user.id)

### Coverage Patterns

For defensive error handling that is difficult to trigger in tests, use `coveralls-ignore` comments:

    # coveralls-ignore-start - defensive: production hard-fail, would require prod env
    if Application.get_env(:flux_vale, :env) == :prod do
      raise "TOKEN_SIGNING_SECRET environment variable must be set in production"
    end
    # coveralls-ignore-stop

Use `coveralls-ignore-next-line` for single-line ignores. Note that it ignores the **literal next line** — if you wrap it in a multi-line comment block, it ignores a comment line, not the code, leaving the target line uncovered. Either keep the directive on the line immediately above the code, or use `coveralls-ignore-start`/`coveralls-ignore-stop` around a multi-line comment.

**For multi-line case-clause bodies, always use `coveralls-ignore-start`/`stop`.** A clause like `{:error, _} = e -> e` collapses to one line in your editor, but `mix format` (styler) **re-expands** it to `->` on one line and the body on the next — so `coveralls-ignore-next-line` lands on the clause *head*, leaving the body line flagged as uncovered. You will not notice locally until the quality-gate script runs, then iterate. Use `start`/`stop` to cover the whole clause:

```elixir
# coveralls-ignore-start - defensive: a non-NotFound by_pod error (DB outage) is rare
{:error, _error} = error ->
  error
# coveralls-ignore-stop
```

(Concrete case: `fluxvale-vfz.11`, PR #332 — three quality-gate iterations lost to
`coveralls-ignore-next-line` landing on the clause head while the formatter kept
re-expanding the body.)

#### Codecov/patch does NOT respect `coveralls-ignore`

The local quality-gate Rust script respects `coveralls-ignore` annotations and will report "no uncovered added lines" even for ignored code. But **CI's `codecov/patch` check reads raw LCOV hit counts** and does NOT recognize Elixir's `coveralls-ignore` comments — every line marked with them shows as uncovered and fails the gate.

**When you must satisfy codecov/patch, restructure defensive code to avoid uncovered lines entirely** rather than relying on `coveralls-ignore`:

- Merge guard branches: `is_nil(actor) or pod.user_id != actor.id` instead of two separate `cond` clauses (the second is covered by the non-owner test)
- Use unconditional `Logger.warning/1` instead of a `case result do {:ok, _} -> :ok; {:error, e} -> Logger.error(...)` (the error branch is hard to trigger)
- Remove branches that can't be reached in tests (e.g., a `kubeconfig_path != nil` guard when no test cluster sets one)

### Mocking with Mimic

This repo uses **`:mimic`** (already a dependency) for all test mocking — never add Bypass or Mox.

- **Register once in `test/test_helper.exs`** via `Mimic.copy/1` (e.g. `Mimic.copy(Req)`, `Mimic.copy(Kubereq)`), then `use Mimic` in the test module and stub with `stub/3` / `expect/3`. See `test/flux_vale/clients/k8s/resources/service_test.exs` for the canonical pattern.
- **Mocking third-party modules is expected here.** Modules the repo doesn't own (`Kubereq`, `Req`, `File`, `Kubereq.Kubeconfig`) are mocked freely — this is the established pattern, not a smell. Do NOT recommend "dependency injection" or "never mock modules you don't own" for this codebase.
- **Mimic test modules use `async: true`.** Reserve `async: false` for GenServer / `Application`-env tests that mutate global state (e.g. `test/flux_vale/clients/k8s/client_test.exs`). `async: false` **breaks Mimic's per-process stub ownership** — under `async: false`, stubs raise `** (ArgumentError) Stub cannot be called by the current process. Only the global owner is allowed.` The `async: false` K8s Client test is *not* a Mimic test and is not a general convention.
- **Mocked K8s deploy-path tests validate shape, not ordering.** The pod deploy tests (`pod_test.exs`) stub every K8s call via Mimic, so they assert each resource's manifest SHAPE and call ARGUMENTS but NOT cross-resource dependencies or creation order. When adding a Secret/ConfigMap that a container references via `env.secretKeyRef`/`envFrom`, it MUST be created BEFORE `Deployment.create` in `deploy_k8s_resources`'s `with` chain — K8s does not defer env resolution, and a missing Secret produces a transient `CreateContainerConfigError` whose `ReplicaFailure` condition the status reconciler can demote to `:error`. Reason about ordering explicitly; the mocks will not catch a misorder. (Concrete miss: vfz.12 originally placed `maybe_create_sftp_admin_secret` after `Deployment.create`; only the automated review caught it — PR #325.)

### Local Test Database

The platform test suite needs PostgreSQL on `localhost:5432` with user/password `postgres`/`postgres` and database `flux_vale_test`. No dev `docker-compose.yml` ships it; start one with:

```bash
# --restart unless-stopped so the container survives host reboots and
# transient kills (otherwise long sessions hit "couldn't be created: killed").
docker run -d --restart unless-stopped --name fluxvale-test-pg \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=flux_vale_test -p 5432:5432 postgres:16-alpine
```

The `--restart unless-stopped` flag means the container survives host reboots, so on a machine that has run tests before it usually already exists (stopped). If `docker run` errors with "name already in use", start the existing container instead of recreating:

```bash
docker start fluxvale-test-pg
```

#### Never debug with `mix run -e` against `MIX_ENV=test`

`mix run -e` writes directly to the database, bypassing the ExUnit sandbox. Any data it inserts persists and collides with future test runs, producing spurious failures that look like real regressions. To probe database behavior, write a one-off test (which runs in a sandboxed transaction) or use `iex -S mix` with explicit transaction wrapping.

#### The test DB is shared across worktrees

All worktrees share the same `fluxvale-test-pg` container and the same `flux_vale_test` database. If one worktree's migrations diverge from another's (e.g., a branch adds a column that `main` doesn't have yet), tests in the other worktree will fail with schema errors (constraint violations, missing columns). Reset when schema errors appear after switching worktrees:

```bash
MIX_ENV=test mix ecto.drop && MIX_ENV=test mix ecto.create && MIX_ENV=test mix ash.migrate
```

<!-- phoenix:elixir-end -->

<!-- phoenix:phoenix-start -->
## Phoenix guidelines

- Remember Phoenix router `scope` blocks include an optional alias which is prefixed for all routes within the scope. **Always** be mindful of this when creating routes within a scope to avoid duplicate module prefixes.

- You **never** need to create your own `alias` for route definitions! The `scope` provides the alias, ie:

      scope "/admin", AppWeb.Admin do
        pipe_through :browser

        live "/users", UserLive, :index
      end

  the UserLive route would point to the `AppWeb.Admin.UserLive` module

- `Phoenix.View` no longer is needed or included with Phoenix, don't use it
<!-- phoenix:phoenix-end -->


<!-- phoenix:html-start -->
## Phoenix HTML guidelines

- Phoenix templates **always** use `~H` or .html.heex files (known as HEEx), **never** use `~E`
- **Always** use the imported `Phoenix.Component.form/1` and `Phoenix.Component.inputs_for/1` function to build forms. **Never** use `Phoenix.HTML.form_for` or `Phoenix.HTML.inputs_for` as they are outdated
- When building forms **always** use the already imported `Phoenix.Component.to_form/2` (`assign(socket, form: to_form(...))` and `<.form for={@form} id="msg-form">`), then access those forms in the template via `@form[:field]`
- **Always** add unique DOM IDs to key elements (like forms, buttons, etc) when writing templates, these IDs can later be used in tests (`<.form for={@form} id="product-form">`)
- For "app wide" template imports, you can import/alias into the `my_app_web.ex`'s `html_helpers` block, so they will be available to all LiveViews, LiveComponent's, and all modules that do `use MyAppWeb, :html` (replace "my_app" by the actual app name)

- Elixir supports `if/else` but **does NOT support `if/else if` or `if/elsif`**. **Never use `else if` or `elseif` in Elixir**, **always** use `cond` or `case` for multiple conditionals.

  **Never do this (invalid)**:

      <%= if condition do %>
        ...
      <% else if other_condition %>
        ...
      <% end %>

  Instead **always** do this:

      <%= cond do %>
        <% condition -> %>
          ...
        <% condition2 -> %>
          ...
        <% true -> %>
          ...
      <% end %>

- HEEx require special tag annotation if you want to insert literal curly's like `{` or `}`. If you want to show a textual code snippet on the page in a `<pre>` or `<code>` block you *must* annotate the parent tag with `phx-no-curly-interpolation`:

      <code phx-no-curly-interpolation>
        let obj = {key: "val"}
      </code>

  Within `phx-no-curly-interpolation` annotated tags, you can use `{` and `}` without escaping them, and dynamic Elixir expressions can still be used with `<%= ... %>` syntax

- HEEx class attrs support lists, but you must **always** use list `[...]` syntax. You can use the class list syntax to conditionally add classes, **always do this for multiple class values**:

      <a class={[
        "px-2 text-white",
        @some_flag && "py-5",
        if(@other_condition, do: "border-red-500", else: "border-blue-100"),
        ...
      ]}>Text</a>

  and **always** wrap `if`'s inside `{...}` expressions with parens, like done above (`if(@other_condition, do: "...", else: "...")`)

  and **never** do this, since it's invalid (note the missing `[` and `]`):

      <a class={
        "px-2 text-white",
        @some_flag && "py-5"
      }> ...
      => Raises compile syntax error on invalid HEEx attr syntax

- **Never** use `<% Enum.each %>` or non-for comprehensions for generating template content, instead **always** use `<%= for item <- @collection do %>`
- HEEx HTML comments use `<%!-- comment --%>`. **Always** use the HEEx HTML comment syntax for template comments (`<%!-- comment --%>`)
- HEEx allows interpolation via `{...}` and `<%= ... %>`, but the `<%= %>` **only** works within tag bodies. **Always** use the `{...}` syntax for interpolation within tag attributes, and for interpolation of values within tag bodies. **Always** interpolate block constructs (if, cond, case, for) within tag bodies using `<%= ... %>`.

  **Always** do this:

      <div id={@id}>
        {@my_assign}
        <%= if @some_block_condition do %>
          {@another_assign}
        <% end %>
      </div>

  and **Never** do this – the program will terminate with a syntax error:

      <%!-- THIS IS INVALID NEVER EVER DO THIS --%>
      <div id="<%= @invalid_interpolation %>">
        {if @invalid_block_construct do}
        {end}
      </div>
<!-- phoenix:html-end -->

<!-- phoenix:liveview-start -->
## Phoenix LiveView guidelines

- **Never** use the deprecated `live_redirect` and `live_patch` functions, instead **always** use the `<.link navigate={href}>` and  `<.link patch={href}>` in templates, and `push_navigate` and `push_patch` functions LiveViews
- **Avoid LiveComponent's** unless you have a strong, specific need for them
- LiveViews should be named like `AppWeb.WeatherLive`, with a `Live` suffix. When you go to add LiveView routes to the router, the default `:browser` scope is **already aliased** with the `AppWeb` module, so you can just do `live "/weather", WeatherLive`

### LiveView streams

- **Always** use LiveView streams for collections for assigning regular lists to avoid memory ballooning and runtime termination with the following operations:
  - basic append of N items - `stream(socket, :messages, [new_msg])`
  - resetting stream with new items - `stream(socket, :messages, [new_msg], reset: true)` (e.g. for filtering items)
  - prepend to stream - `stream(socket, :messages, [new_msg], at: -1)`
  - deleting items - `stream_delete(socket, :messages, msg)`

- When using the `stream/3` interfaces in the LiveView, the LiveView template must 1) always set `phx-update="stream"` on the parent element, with a DOM id on the parent element like `id="messages"` and 2) consume the `@streams.stream_name` collection and use the id as the DOM id for each child. For a call like `stream(socket, :messages, [new_msg])` in the LiveView, the template would be:

      <div id="messages" phx-update="stream">
        <div :for={{id, msg} <- @streams.messages} id={id}>
          {msg.text}
        </div>
      </div>

- LiveView streams are *not* enumerable, so you cannot use `Enum.filter/2` or `Enum.reject/2` on them. Instead, if you want to filter, prune, or refresh a list of items on the UI, you **must refetch the data and re-stream the entire stream collection, passing reset: true**:

      def handle_event("filter", %{"filter" => filter}, socket) do
        # re-fetch the messages based on the filter
        messages = list_messages(filter)

        {:noreply,
         socket
         |> assign(:messages_empty?, messages == [])
         # reset the stream with the new messages
         |> stream(:messages, messages, reset: true)}
      end

- LiveView streams *do not support counting or empty states*. If you need to display a count, you must track it using a separate assign. For empty states, you can use Tailwind classes:

      <div id="tasks" phx-update="stream">
        <div class="hidden only:block">No tasks yet</div>
        <div :for={{id, task} <- @stream.tasks} id={id}>
          {task.name}
        </div>
      </div>

  The above only works if the empty state is the only HTML block alongside the stream for-comprehension.

- When updating an assign that should change content inside any streamed item(s), you MUST re-stream the items
  along with the updated assign:

      def handle_event("edit_message", %{"message_id" => message_id}, socket) do
        message = Chat.get_message!(message_id)
        edit_form = to_form(Chat.change_message(message, %{content: message.content}))

        # re-insert message so @editing_message_id toggle logic takes effect for that stream item
        {:noreply,
         socket
         |> stream_insert(:messages, message)
         |> assign(:editing_message_id, String.to_integer(message_id))
         |> assign(:edit_form, edit_form)}
      end

  And in the template:

      <div id="messages" phx-update="stream">
        <div :for={{id, message} <- @streams.messages} id={id} class="flex group">
          {message.username}
          <%= if @editing_message_id == message.id do %>
            <%!-- Edit mode --%>
            <.form for={@edit_form} id="edit-form-#{message.id}" phx-submit="save_edit">
              ...
            </.form>
          <% end %>
        </div>
      </div>

- **Never** use the deprecated `phx-update="append"` or `phx-update="prepend"` for collections

### LiveView JavaScript interop

- Remember anytime you use `phx-hook="MyHook"` and that JS hook manages its own DOM, you **must** also set the `phx-update="ignore"` attribute
- **Always** provide an unique DOM id alongside `phx-hook` otherwise a compiler error will be raised

LiveView hooks come in two flavors, 1) colocated js hooks for "inline" scripts defined inside HEEx,
and 2) external `phx-hook` annotations where JavaScript object literals are defined and passed to the `LiveSocket` constructor.

#### Inline colocated js hooks

**Never** write raw embedded `<script>` tags in heex as they are incompatible with LiveView.
Instead, **always use a colocated js hook script tag (`:type={Phoenix.LiveView.ColocatedHook}`)
when writing scripts inside the template**:

    <input type="text" name="user[phone_number]" id="user-phone-number" phx-hook=".PhoneNumber" />
    <script :type={Phoenix.LiveView.ColocatedHook} name=".PhoneNumber">
      export default {
        mounted() {
          this.el.addEventListener("input", e => {
            let match = this.el.value.replace(/\D/g, "").match(/^(\d{3})(\d{3})(\d{4})$/)
            if(match) {
              this.el.value = `${match[1]}-${match[2]}-${match[3]}`
            }
          })
        }
      }
    </script>

- colocated hooks are automatically integrated into the app.js bundle
- colocated hooks names **MUST ALWAYS** start with a `.` prefix, i.e. `.PhoneNumber`

#### External phx-hook

External JS hooks (`<div id="myhook" phx-hook="MyHook">`) must be placed in `assets/js/` and passed to the
LiveSocket constructor:

    const MyHook = {
      mounted() { ... }
    }
    let liveSocket = new LiveSocket("/live", Socket, {
      hooks: { MyHook }
    });

#### Pushing events between client and server

Use LiveView's `push_event/3` when you need to push events/data to the client for a phx-hook to handle.
**Always** return or rebind the socket on `push_event/3` when pushing events:

    # re-bind socket so we maintain event state to be pushed
    socket = push_event(socket, "my_event", %{...})

    # or return the modified socket directly:
    def handle_event("some_event", _, socket) do
      {:noreply, push_event(socket, "my_event", %{...})}
    end

Pushed events can then be picked up in a JS hook with `this.handleEvent`:

    mounted() {
      this.handleEvent("my_event", data => console.log("from server:", data));
    }

Clients can also push an event to the server and receive a reply with `this.pushEvent`:

    mounted() {
      this.el.addEventListener("click", e => {
        this.pushEvent("my_event", { one: 1 }, reply => console.log("got reply from server:", reply));
      })
    }

Where the server handled it via:

    def handle_event("my_event", %{"one" => 1}, socket) do
      {:reply, %{two: 2}, socket}
    end

### LiveView tests

- `Phoenix.LiveViewTest` module and `LazyHTML` (included) for making your assertions
- Form tests are driven by `Phoenix.LiveViewTest`'s `render_submit/2` and `render_change/2` functions
- Come up with a step-by-step test plan that splits major test cases into small, isolated files. You may start with simpler tests that verify content exists, gradually add interaction tests
- **Always reference the key element IDs you added in the LiveView templates in your tests** for `Phoenix.LiveViewTest` functions like `element/2`, `has_element/2`, selectors, etc
- **Never** tests again raw HTML, **always** use `element/2`, `has_element/2`, and similar: `assert has_element?(view, "#my-form")`
- Instead of relying on testing text content, which can change, favor testing for the presence of key elements
- Focus on testing outcomes rather than implementation details
- Be aware that `Phoenix.Component` functions like `<.form>` might produce different HTML than expected. Test against the output HTML structure, not your mental model of what you expect it to be
- When facing test failures with element selectors, add debug statements to print the actual HTML, but use `LazyHTML` selectors to limit the output, ie:

      html = render(view)
      document = LazyHTML.from_fragment(html)
      matches = LazyHTML.filter(document, "your-complex-selector")
      IO.inspect(matches, label: "Matches")

<!-- phoenix:liveview-end -->

## Ash Domain Conventions

### Domain modules are thin interfaces (`defdelegate` only)

A domain module (`use Ash.Domain`) must stay a **clean interface** — it declares
its `resources` block and exposes public operations via `defdelegate`, but
**never** defines business logic directly. Put the orchestration in a sibling
`<Domain>.Operations` module and re-export it from the domain. A new operation
goes in `Operations`, then gets a one-line `defdelegate` on the domain — never a
`def` on the domain itself.

**Canonical pattern** (`Billing` and `Identity` follow this):

```elixir
# lib/flux_vale/domains/billing.ex — interface only, no business logic
defmodule FluxVale.Billing do
  use Ash.Domain, otp_app: :flux_vale

  alias FluxVale.Billing.Operations

  resources do
    resource Wallet
    resource CreditTransaction
  end

  defdelegate ensure_wallet(org), to: Operations
  defdelegate post(wallet, type, amount, reason, opts \\ []), to: Operations
  defdelegate balance(wallet), to: Operations
end
```

```elixir
# lib/flux_vale/domains/billing/operations.ex — orchestration lives here
defmodule FluxVale.Billing.Operations do
  @moduledoc """
  Billing operations: wallet provisioning, ledger posting, and balance reads.
  All operations run with `authorize?: false` (system-facing entry points).
  """

  def ensure_wallet(%Organization{} = org) do
    # ...implementation...
  end
end
```

**Reference implementations:**

- `lib/flux_vale/domains/billing.ex` + `lib/flux_vale/domains/billing/operations.ex`
- `lib/flux_vale/domains/identity.ex` + `lib/flux_vale/domains/identity/operations.ex`

### Legacy exception: `Accounts`

The `Accounts` domain predates this convention — `provision_personal_org/1` is
defined directly on `FluxVale.Accounts` (`lib/flux_vale/domains/accounts.ex`).
**Do not replicate this pattern in new code.** `fluxvale-3th` tracks its refactor
to match the `Billing.Operations` layout; until then, treat `Accounts` as the
exception, not the template. When adding a new operation to `Accounts`, put it
in a new `FluxVale.Accounts.Operations` module rather than extending the legacy
inline `def`.

### Why this convention exists

- **Single entry point.** Callers depend on `FluxVale.Billing`, not its
  internals — the `Operations` module can be restructured without a wide rename.
- **Authorization boundary.** System operations that run with `authorize?: false`
  (wallet provisioning, token pruning, welcome-credit grants) are grouped in one
  `Operations` module whose `@moduledoc` explains why, rather than scattered
  across `def`s on the domain where the `authorize?: false` intent is invisible.

## Ash Resource Module Quirks

Friction points that recur when authoring functions on or consuming Ash
resources. The first three are the *mechanical* reason business logic must live
on a sibling `Operations` module — see "Ash Domain Conventions" above for the
convention itself. The rest are consuming-side gotchas (struct patterns,
`for_create`, and `get? true` read errors) that cost real debug cycles when
forgotten.

### `Ash.Query.filter/1` does not expand inside resource modules

**Symptom.** Defining a function on a `use Ash.Resource` module that calls
`Ash.Query.filter/1` fails at compile time with errors like
`misplaced operator ^now` or `undefined variable expires_at`.

**Cause.** The Spark DSL compilation interferes with macro expansion of
`Ash.Query.filter/1` inside a resource module's function bodies. The pin
operator (`^`) and attribute references are misinterpreted by the DSL parser.

**Fix.** Put any logic that uses `Ash.Query.filter/1` (or builds queries from
`Ash.Query.for_read/3`) on the sibling `Operations` module with
`require Ash.Query` at the top — never as a `def` on the resource itself:

```elixir
# lib/flux_vale/domains/identity/operations.ex
defmodule FluxVale.Identity.Operations do
  require Ash.Query  # required for Ash.Query.filter/for_read macros

  alias FluxVale.Identity.Token

  def prune_expired_tokens(opts \\ []) do
    Token
    |> Ash.Query.for_read(:read_expired, %{})
    |> Ash.bulk_destroy(:destroy, %{}, opts)
  end
end
```

**Reference:** `lib/flux_vale/domains/identity/operations.ex` (canonical
implementation that hit this exact quirk during `fluxvale-syz`, PR #285).

### `AshAuthentication.TokenResource` exposes no generic `:read` action

**Symptom.** `Ash.Query.for_read(:read, %{})` on the Token resource fails with
`No such read action: :read`.

**Cause.** `AshAuthentication.TokenResource` does **not** define a generic
`:read` action — only purpose-specific read actions. The available read actions
are: `:get_token`, `:read_expired`, `:revoked?`, `:get_confirmation_changes`.

**Fix.** Use the action that matches the intent. For "find all expired tokens"
this is `:read_expired`:

```elixir
Token
|> Ash.Query.for_read(:read_expired, %{})
|> Ash.bulk_destroy(:destroy, %{}, opts)
```

Do not attempt to add a `read :read do ... end` action to the Token resource —
the extension owns its actions, and a hand-rolled one will collide with its
internal expectations.

### Token has no primary read action

**Symptom.** `Ash.get!(Token, jti)` and `Ash.read!(Token)` fail with
`No primary action of type :read`.

**Cause.** Same root cause as above — `AshAuthentication.TokenResource` does
not designate any of its read actions as `primary? true`, so the generic
`Ash.read!/1` / `Ash.get!/2` entry points have no default action to invoke.

**Fix.** In tests, query the token table directly via Ecto rather than going
through Ash's read API:

```elixir
# In a token-janitor test, verify the record was destroyed:
refute FluxVale.Repo.exists?(from t in "tokens", where: t.jti == ^jti)
```

For non-test code that needs to fetch a specific token, use
`Ash.Query.for_read(:get_token, %{token: token_string})` instead of `Ash.get!/2`.

### Struct patterns fail inside a resource module's own helpers

**Symptom.** A private helper on a `use Ash.Resource` module that pattern-matches
its argument on the struct — `%__MODULE__{sftp_enabled: true}` or
`%FluxVale.Infrastructure.Pod{...}` — fails to compile with
`__struct__/1 is undefined, cannot expand struct` / "cyclic module usage".

**Cause.** Struct expansion in an Ash resource module's function heads runs
before Spark has finished defining the struct (the DSL compilation order
conflicts with the struct reference), even using `%__MODULE__{}`. The error is
identical whether you name the module or use `__MODULE__`.

**Fix.** Pattern-match helper arguments on a **plain map** `%{attr: val}`, never
on the struct. Every existing `maybe_*` deploy helper follows this — see
`maybe_create_sftp_service/3` and `maybe_provision_sftp_creds/1` in `pod.ex`:

```elixir
# WRONG — fails with cyclic-module / struct-undefined at compile:
defp maybe_provision_sftp_creds(%Pod{sftp_enabled: true, storage_gb: gb} = pod) when gb > 0 do
  ...
end

# RIGHT — plain-map pattern, matches the existing helper convention:
defp maybe_provision_sftp_creds(%{sftp_enabled: true, storage_gb: gb} = pod) when gb > 0 do
  ...
end
```

(Concrete case: `fluxvale-vfz.11`, PR #332 — hit twice, first `%Pod{}` then
`%__MODULE__{}`, before falling back to the map pattern.)

### `Ash.Changeset.for_create/4` takes a resource **module**, not a struct

**Symptom.** `ArgumentError: The first argument of Ash.Changeset.for_create/2-4
must be a resource module. Got: %MyResource{...}`.

**Cause.** `for_create/4`'s first argument is the resource **module**
(e.g. `FluxVale.Infrastructure.SftpCredential`), not an instance struct. This is
the opposite instinct from Ecto (`%Ecto.Schema{} |> cast(...)`) and easy to get
backwards when building a create changeset.

**Fix.** Pipe the module, not a struct:

```elixir
# WRONG:
%SftpCredential{} |> Ash.Changeset.for_create(:action, attrs, authorize?: false) |> Ash.create()

# RIGHT:
SftpCredential |> Ash.Changeset.for_create(:action, attrs, authorize?: false) |> Ash.create()
```

### `get? true` reads wrap `NotFound` inside `Ash.Error.Invalid`

**Symptom.** Matching `{:error, %Ash.Error.Query.NotFound{}}` on the result of a
`get? true` code_interface read (e.g. `SftpCredential.by_pod/1`) never matches —
the "not found" case falls through to a generic error handler and the lookup is
mistaken for a real failure.

**Cause.** Ash `get? true` reads return the NotFound error **nested** inside an
`Ash.Error.Invalid` wrapper: `{:error, %Ash.Error.Invalid{errors:
[%Ash.Error.Query.NotFound{}]}}`, not a bare `%NotFound{}`.

**Fix.** Match on the **wrapped** shape, or treat any `{:error, _}` uniformly
when the distinction doesn't matter:

```elixir
# Match the wrapped NotFound explicitly (when you must distinguish not-found
# from a real error):
case SftpCredential.by_pod(pod.id, authorize?: false) do
  {:ok, credential} -> ...
  {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{} | _rest]}} -> create!(...)
  {:error, _other} = error -> error   # a real error (DB outage, etc.)
end

# Or, when not-found and real-error should behave the same, don't distinguish:
case SftpCredential.by_pod(pod.id, authorize?: false) do
  {:ok, credential} -> ...
  {:error, _error} -> :ok   # not-found OR transient error — nothing to do
end
```

(Concrete case: `fluxvale-vfz.11`, PR #332 — the bare-`%NotFound{}` match caused
3 test failures before the wrapped shape was recognized.)

## Migration Best Practices

### PostgreSQL Extensions

- **Use `citext` for case-insensitive fields** (e.g., email addresses):

      def up do
        execute("CREATE EXTENSION IF NOT EXISTS citext")
        create table(:users, primary_key: false) do
          add(:email, :citext, null: false)
          ...
        end
      end

      def down do
        drop(table(:users))
        execute("DROP EXTENSION IF EXISTS citext")
      end

### Indexing

- **Always add indexes on foreign keys and lookup fields**:
  - Token table subjects for revocation lookups: `create index(:tokens, [:subject])`
  - User emails for authentication lookups: `create unique_index(:users, [:email])`

### Resource Snapshots

- When using `mix ash.codegen`, always commit both the migration file AND the resource snapshot files in `priv/resource_snapshots/`

### Reviewing ash.codegen Output

`mix ash.codegen` auto-generates migrations from Ash resource snapshots. It can produce **unintended changes on unrelated tables** — for example, making a previously NOT NULL column nullable because the Ash resource's `allow_nil?` attribute changed, even though the database constraint was intentionally kept NOT NULL via a guardrail migration.

**Before committing any auto-generated migration:**

1. **Read the generated migration file completely.** Check every `alter table(...)` and `modify` statement.
2. **Verify scope.** The migration should only touch tables related to your changes. If it modifies an unrelated table, make that portion a no-op.
3. **Check null constraint changes.** `modify :column, :type, null: true` makes a column nullable. Verify this is intentional. If a previous guardrail migration enforced NOT NULL with a moduledoc explaining why, the new migration should be a no-op — not undo the guardrail.
4. **Check for deleted migration files.** If `ash.codegen` deletes an existing migration, understand why. Guardrail migrations (manually edited to preserve constraints) should be restored.
5. **Commit snapshots alongside migrations.** The `priv/resource_snapshots/` directory tracks Ash's understanding of the database schema. Missing snapshots cause future `ash.codegen` runs to produce incorrect diffs.

### Intentional Snapshot Omission

Sometimes you intentionally set `allow_nil?: true` on an Ash attribute while keeping the DB column `NOT NULL`. This is the pattern for **derived fields** — attributes populated by change modules (e.g., `ResolveClusterFromRegion`, `DeriveFromAppVersion`) that must run before validations. See `user_id`, `cluster_id`, `image`, and `port` on the Pod resource for examples.

In this case:
1. Set `allow_nil?: true` on the Ash attribute (removes auto-validations that fire before changes)
2. Add explicit `validate present(:field)` in the `validations` block (runs after changes)
3. Keep the DB column `NOT NULL` from the original migration
4. **Delete the generated migration** if `ash.codegen` produces one that would make the column nullable
5. **Delete the generated snapshot** so future `ash.codegen` runs don't detect a diff and regenerate the migration

The DB `NOT NULL` constraint provides the final safety net. The explicit validations catch missing values before the DB insert. This is the same pattern used by `user_id` since the project's inception.

#### The `pods` nullable drift recurs on EVERY `ash.codegen` run

Because the stored `pods` snapshot records `cluster_id`/`port`/`image` as `allow_nil?: false` while the Pod resource declares `allow_nil?: true`, **every** `mix ash.codegen` re-detects this diff and emits a migration making them nullable, plus a regenerated `pods` snapshot. This is expected and unavoidable with this pattern. When you run codegen for an unrelated resource:

1. **Discard the generated pods alter** — delete the `alter table(:pods) do modify ... null: true ... end` block from the generated migration (or, if codegen produced a standalone pods-drift migration file, delete that file entirely).
2. **Delete the regenerated `pods` snapshot** — remove the newly created `priv/resource_snapshots/repo/pods/<new-timestamp>.json`, keeping the prior snapshot as canonical.
3. **Keep your intended resource's migration + snapshot** (e.g. the new table you actually added).

If you skip step 1, the pods columns become nullable and undo the guardrail. If you skip step 2, the next codegen re-detects the diff anyway — but leaving the stale snapshot around also makes future diffs noisier, so delete it.

This drift is the known cost of the derived-field pattern above; it is not a bug in your change.

#### Adding a REAL new `pods` column (different from the unrelated-resource case)

The rule above is for running codegen for an *unrelated* resource. When you are **adding a legitimate new column to `pods`** (e.g. `deployed_at`), you must commit a snapshot for it — otherwise the next codegen re-detects the new column as missing and re-emits its migration on every run. The codegen-generated snapshot will record your new column **and** the three derived-field columns as `allow_nil?: true` (the drift), so don't commit it verbatim:

1. **Keep the generated migration** after stripping the `modify ... null: true` drift lines for `cluster_id`/`port`/`image` (so only your `add :new_column` remains).
2. **Commit the generated snapshot, but hand-revert the three drift columns back to `allow_nil?: false`** — i.e. the snapshot should record your new column (`allow_nil?: true` for a nullable column) plus `cluster_id`/`port`/`image` still `allow_nil?: false`. This preserves the NOT NULL guardrails in Ash's source-of-truth while recording the new column.

Verify with a follow-up `mix ash.codegen <name>` run: it should emit **only** the 3-column nullable drift migration (the unavoidable recurring drift above), **not** your new column. Concrete case: ozu.4 first deleted the whole regenerated snapshot (following the unrelated-resource rule) and the Ash review flagged that `deployed_at` needed a snapshot; the correct snapshot records `deployed_at` while keeping the three guardrail columns `allow_nil?: false`.

## Ash JSON:API Pitfalls

### Action arguments must have `public?: true`

Ash JSON:API **silently drops** action arguments from the request body if they don't have `public?: true`. The argument works via RPC (`Pod.create!`) but is invisible to the JSON:API layer.

**Wrong** (argument silently ignored by JSON:API):
```elixir
argument :region, :string, allow_nil?: true
```

**Correct**:
```elixir
argument :region, :string, allow_nil?: true, public?: true
```

The filtering happens in `deps/ash_json_api/lib/ash_json_api/request.ex` — the `parse_attributes/1` function checks `argument.public?` when mapping fields from the `attributes` hash to action arguments. Without `public?: true`, the field is silently ignored.

**Always add `public?: true`** to action arguments that should be receivable via JSON:API.

### Auto-validations from `allow_nil?: false` fire before changes

Ash auto-generates presence validations from `allow_nil?: false`. These fire **before** change modules run, causing derived fields to fail validation even when change modules would set them. This affects the JSON:API path specifically.

If a field is derived by a change module (e.g., `ResolveClusterFromRegion` sets `cluster_id`), use the `allow_nil?: true` + explicit validation pattern described in the "Intentional Snapshot Omission" section above.

**`before_action` hooks also run after validations.** Only the inline `change fn` body runs before validations; `before_action` hooks are deferred until after validations pass. If a derived field is set inside a `before_action` callback (not inline in the `change fn`), an explicit `validate present(:field)` will fail with "is required: nil". Set derived fields **inline in the `change fn`**, not in `before_action`.

### Create actions cannot use filter-based authorization

Ash policy checks that reference data (`relates_to_actor_via`, `expr(exists(...))`) **cannot authorize create actions** — they require reading a record, and the record doesn't exist yet at authorization time. The error is:

```
Cannot use a filter to authorize a create.
```

**Fix:** Use `authorize_if actor_present()` for the create policy, then validate ownership **inline in the `change fn`**:

```elixir
policy action_type(:create) do
  authorize_if actor_present()
end

# In the action's change fn:
change fn changeset, _context ->
  pod_id = Ash.Changeset.get_argument(changeset, :pod_id)
  actor = changeset.context[:private][:actor]
  pod = Pod.get_by_id!(pod_id, authorize?: false)

  if is_nil(actor) or pod.user_id != actor.id do
    Ash.Changeset.add_error(changeset, field: :pod_id, message: "not authorized")
  else
    # proceed
  end
end
```

**Reference:** `SftpCredential` resource (fluxvale-vfz.10, PR #317).

### `:update_status` rejects no-op status transitions

The Pod resource's `:update_status` action has a `StatusTransition` validation that rejects transitions where the status doesn't change (a no-op). If you use `:update_status` to flip an unrelated attribute (e.g., `force_change_attribute(:sftp_enabled, true)` with empty `%{}` status params), the validation silently rejects the update.

**Fix:** Use the `:update` action (which accepts `[:name, :env_vars]` but has no status-transition validation) for attribute-only changes that don't transition pod status:

```elixir
# Wrong — StatusTransition rejects the no-op:
pod |> Ash.Changeset.for_update(:update_status, %{}, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:sftp_enabled, enabled)

# Correct — :update has no status-transition validation:
pod |> Ash.Changeset.for_update(:update, %{}, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:sftp_enabled, enabled)
```

## Formatter (styler) quirks

### Styler rewrites pipes that start at an Ash code_interface bang function

`mix format` (via `styler`) rewrites a pipe whose first step is an Ash code_interface bang function that takes a keyword opts list. For example:

```elixir
# you write:
Organization.read!(authorize?: false) |> Enum.filter(&(&1.slug == "x"))

# styler rewrites to (valid, but obscure):
[authorize?: false] |> Organization.read!() |> Enum.filter(&(&1.slug == "x"))
```

This is **semantically valid** — `read!/1` accepts the piped keyword list as its opts arg — but it reads as broken (piping a bare keyword list into `read!`). It recurs for any pipe starting at `read!/1`, `get!/1`, etc. To avoid it, bind the read to a variable first, which styler leaves alone:

```elixir
all = Organization.read!(authorize?: false)
Enum.filter(all, &(&1.slug == "x"))
```

### config.exs `import_config` comment gets displaced

Adding a `config` block to `config/config.exs` may cause styler to pull the `# Import environment specific config...` Phoenix boilerplate comment up into (or above) the adjacent config block (e.g. `config :tailwind`), away from `import_config`. This is a styler comment-reassociation quirk, not a real formatting error.

Either accept the formatter output, or remove the displaced comment — `import_config "#{config_env()}.exs"` at the bottom is self-documenting. **Don't fight it by repositioning;** `mix format` will just move it again. (This bit twice in the ozu.2 session before the pattern was recognized.)

## Security Checklist

### Session Security

- **Always prevent session fixation attacks** by using `configure_session(renew: true)` when creating sessions:

      conn =
        conn
        |> configure_session(renew: true)  # Prevents session fixation
        |> put_session(conn, :user_id, user.id)

- **Session cookie must have `secure: true` in production.** The `@session_options` module attribute in `endpoint.ex` uses `Application.compile_env(:flux_vale, :env) == :prod` for the `secure` flag. Never hardcode `secure: false` — it causes browsers to drop the session cookie on HTTPS connections, especially after cross-origin OIDC redirects.
- **Session cookie domain must be set in production.** The `FluxValeWeb.Plugs.Session` wrapper plug reads `:session_domain` from app env (set in `runtime.exs` from `PHX_HOST`). Without a domain, the cookie is host-only and is dropped when Cloudflare canonicalizes between `www.fluxvale.com` and bare `fluxvale.com`.

### Production Secrets

- **Fail hard in production if required secrets are missing**:

      case System.get_env("TOKEN_SIGNING_SECRET") do
        secret when is_binary(secret) and secret != "" ->
          {:ok, secret}

        _nil_or_empty ->
          if Application.get_env(:flux_vale, :env) == :prod do
            raise "TOKEN_SIGNING_SECRET environment variable must be set in production"
          end
          # Development/test fallback
          {:ok, Application.compile_env(:flux_vale, :token_signing_secret, "fallback")}
      end

### Email Enumeration Prevention

- Always return the same response (e.g., 200 OK) for authentication requests regardless of whether the user exists
- This prevents attackers from determining which emails are registered
