---
name: review-phoenix
description: Deep code review skill for Phoenix framework code. Checks for routing conventions, HEEx templates, LiveView patterns, component usage, and Phoenix-specific testing practices. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to Phoenix web layer code (controllers, LiveViews, templates, routers, channels). Called from quality-gate Step 9 when web layer files changed.
---

# Phoenix Code Review

This skill guides a focused, one-shot code review of Phoenix framework code changes. It covers the web layer: routing, templates, LiveViews, components, and controllers. For pure Elixir language code, use the `review-elixir` skill. For Ash Framework code, use the `review-ash-framework` skill.

## When to Use

- When `apps/platform/lib/flux_vale_web/**` files are in the PR diff
- When `apps/platform/lib/flux_vale_web/live/**` files change
- When router, controller, or template files are modified
- When reviewing HEEx templates, LiveViews, or Phoenix channels

**Never use this skill for:** Pure Elixir domain logic (use `review-elixir`).
**Never use this skill for:** Ash resources or domains (use `review-ash-framework`).

## Review Checklist

### Router & Routing

1. **Scope Aliases**
   - Verify `scope` aliases are used correctly (don't double-alias)
   - Remember `scope "/admin", AppWeb.Admin do` makes `live "/users", UserLive` point to `AppWeb.Admin.UserLive`
   - Never create manual `alias` for route definitions inside a scope
   ```elixir
   # GOOD
   scope "/admin", AppWeb.Admin do
     pipe_through :browser
     live "/users", UserLive, :index
   end

   # BAD
   scope "/admin" do
     alias AppWeb.Admin
     pipe_through :browser
     live "/users", Admin.UserLive, :index
   end
   ```

2. **Pipe Through**
   - Verify correct pipelines are applied (`:browser`, `:api`, custom)
   - Check authentication pipelines are applied to protected routes
   - Don't apply `:browser` pipeline to API routes

3. **Live Sessions**
   - Use `live_session` for grouping authenticated LiveViews
   - Pass `current_scope` to `live_session` for authenticated routes
   - Ensure `current_scope` is passed to `<Layouts.app>` in templates
   - Remember: missing `current_scope` assign means routing or layout error

4. **Route Helpers**
   - Prefer path helpers over hardcoded strings: `Routes.user_path(conn, :index)`
   - Use `~p` sigil for static paths in Phoenix 1.7+
   - Don't build URLs manually — use URL helpers

### Templates (HEEx)

1. **Syntax Basics**
   - Always use `~H` or `.html.heex`, never `~E`
   - Use `{...}` for attribute interpolation
   - Use `<%= ... %>` for block constructs in tag bodies
   - Never use `<%= ... %>` inside tag attributes
   ```elixir
   # GOOD
   <div id={@id} class={@class}>
     <%= if @show do %>
       <p>{@message}</p>
     <% end %>
   </div>

   # BAD
   <div id="<%= @id %>">
     {if @show do}
       <p>{@message}</p>
     {end}
   </div>
   ```

2. **Forms**
   - Always use `Phoenix.Component.form/1` and `inputs_for/1`
   - Never use `Phoenix.HTML.form_for` or `Phoenix.HTML.inputs_for`
   - Always use `to_form/2` and access via `@form[:field]`
   - Always add unique DOM IDs to testable elements (`id="product-form"`)
   ```elixir
   <.form for={@form} id="user-form" phx-submit="save">
     <.input field={@form[:email]} type="email" label="Email" />
     <.button>Save</.button>
   </.form>
   ```

3. **Conditionals**
   - Never use `else if` / `elsif` — use `cond` or `case`
   - Use `<%= if ... do %>` for block-level conditionals
   - Use `{@condition && <div>...</div>}` for simple conditional rendering
   ```elixir
   # GOOD
   <%= cond do %>
     <% @status == :active -> %>
       <span class="text-green">Active</span>
     <% @status == :pending -> %>
       <span class="text-yellow">Pending</span>
     <% true -> %>
       <span class="text-gray">Unknown</span>
   <% end %>

   # BAD
   <%= if @status == :active do %>
     <span>Active</span>
   <% else if @status == :pending %>  # INVALID in Elixir!
     <span>Pending</span>
   <% end %>
   ```

4. **CSS Classes**
   - Always use list syntax for multiple classes:
     ```elixir
     <a class={[
       "px-2 text-white",
       @some_flag && "py-5",
       if(@other_condition, do: "border-red-500", else: "border-blue-100")
     ]}>
     ```
   - Wrap `if` inside `{...}` expressions with parentheses
   - Never use bare tuple syntax for classes (missing `[` and `]`)

5. **Comments**
   - Use `<%!-- comment --%>` for HEEx HTML comments
   - Don't use HTML `<!-- -->` inside HEEx (won't work correctly)

6. **Iteration**
   - Use `<%= for item <- @collection do %>` never `<% Enum.each %>`
   - Always provide `key` for list items (stable ID, not index)
   ```elixir
   # GOOD
   <%= for item <- @items do %>
     <div id={"item-#{item.id}"}>
       {item.name}
     </div>
   <% end %>

   # BAD
   <% Enum.each(@items, fn item -> %>
     <div>{item.name}</div>
   <% end) %>
   ```

7. **Literal Curly Braces**
   - Use `phx-no-curly-interpolation` for code blocks showing literal `{` and `}`
   ```elixir
   <code phx-no-curly-interpolation>
     let obj = {key: "val"}
   </code>
   ```

### LiveView

1. **Navigation**
   - Never use deprecated `live_redirect` / `live_patch`
   - Use `<.link navigate={href}>` / `<.link patch={href}>` in templates
   - Use `push_navigate` and `push_patch` in LiveView modules
   ```elixir
   # GOOD
   <.link navigate={~p"/users/#{@user.id}"}>View User</.link>

   # BAD
   <%= live_redirect("View User", to: "/users/#{@user.id}") %>
   ```

2. **Components**
   - Avoid LiveComponents unless specifically needed
   - LiveViews named with `Live` suffix: `WeatherLive`
   - Use function components (`def my_component(assigns)`) over LiveComponents when possible

3. **Streams**
   - **Always use streams for collections** — never assign lists directly
     ```elixir
     stream(socket, :messages, messages, reset: true)
     ```
   - Streams are not enumerable — refetch and reset instead of filtering
   - For empty states, use `only:block` Tailwind trick or track separately
   - When updating streamed items, re-stream with `stream_insert`
   - Never use `phx-update="append"` or `phx-update="prepend"`
   ```elixir
   # Template
   <div id="messages" phx-update="stream">
     <div :for={{id, msg} <- @streams.messages} id={id}>
       {msg.text}
     </div>
   </div>
   ```

4. **JavaScript Interop**
   - `phx-hook` requires unique DOM id AND `phx-update="ignore"` if JS manages DOM
   - Colocated hooks: use `<script :type={Phoenix.LiveView.ColocatedHook}>` with `.Name` prefix
   - External hooks: define in `assets/js/`, pass to `LiveSocket` constructor
   - Always rebind socket on `push_event/3`: `socket = push_event(socket, "event", data)`
   ```elixir
   # Colocated hook
   <input phx-hook=".PhoneNumber" />
   <script :type={Phoenix.LiveView.ColocatedHook} name=".PhoneNumber">
     export default {
       mounted() { ... }
     }
   </script>

   # External hook
   <div id="myhook" phx-hook="MyHook">...</div>
   ```

5. **Event Handling**
   - Use `handle_event/3` for user interactions
   - Validate event parameters before using them
   - Return `{:noreply, socket}` or `{:reply, map, socket}` consistently
   - Use `push_navigate` for redirects after form submission

6. **Forms in LiveView**
   - Use `phx-change` for real-time validation
   - Use `phx-submit` for form submission
   - Handle `phx-auto-recover` for disconnected scenarios
   - Reset forms after successful submission

### Layouts & Components

1. **Layout Usage**
   - Always begin LiveView templates with `<Layouts.app flash={@flash} ...>`
   - `Layouts` is aliased in `my_app_web.ex`, no need to alias again
   - Pass all required assigns to `<Layouts.app>`

2. **Flash Messages**
   - `<.flash_group>` belongs ONLY in `layouts.ex`, forbidden elsewhere
   - Use `put_flash/3` in controllers/LiveViews to set flash
   - Flash messages auto-dismiss or need manual close handling

3. **Built-in Components**
   - Always use `<.icon name="hero-x-mark" class="w-5 h-5"/>` for icons
   - Never use `Heroicons` modules directly
   - Always use `<.input>` from `core_components.ex` when available
   - Custom classes on `<.input>` fully replace defaults (no inheritance)
   ```elixir
   # GOOD
   <.input field={@form[:email]} type="email" class="w-full" />

   # BAD
   <Heroicons.x_mark class="w-5 h-5" />
   ```

4. **Custom Components**
   - Define in `core_components.ex` or separate module
   - Use `attr` macro for type-safe component interfaces
   - Document required and optional attributes
   ```elixir
   attr :user, :map, required: true
   attr :class, :string, default: nil

   def user_card(assigns) do
     ~H"""
     <div class={["p-4 rounded", @class]}>
       <p>{@user.name}</p>
     </div>
     """
   end
   ```

### Controllers

1. **Action Structure**
   - Keep controller actions thin — delegate to context/domain modules
   - Use pattern matching on params
   - Handle both success and error cases explicitly
   ```elixir
   def create(conn, %{"user" => user_params}) do
     case Accounts.create_user(user_params) do
       {:ok, user} ->
         conn
         |> put_flash(:info, "User created")
         |> redirect(to: ~p"/users/#{user.id}")

       {:error, changeset} ->
         render(conn, :new, changeset: changeset)
     end
   end
   ```

2. **Session Management**
   - Always use `configure_session(renew: true)` when creating sessions (prevents fixation)
   - Set session options with `secure: true` in production
   - Clear sensitive session data on logout

3. **Authentication**
   - Use `require_authenticated_user` plug for protected routes
   - Check authorization in the action, not just at the plug level
   - Return 403 for forbidden, 401 for unauthenticated

4. **CSRF Protection**
   - Ensure `protect_from_forgery` is in the pipeline
   - Don't disable CSRF protection without explicit justification
   - Use `Plug.CSRFProtection` correctly in API contexts if needed

### Channels

1. **Channel Structure**
   - Keep channel handlers focused on real-time concerns
   - Validate payloads before broadcasting
   - Use presence for tracking connected users
   - Handle disconnections gracefully

2. **Broadcasting**
   - Use topic naming conventions: `room:lobby`, `user:123`
   - Don't broadcast sensitive data to public topics
   - Rate-limit broadcasts if necessary

### Testing

1. **LiveView Tests**
   - Use `Phoenix.LiveViewTest` and `LazyHTML` for assertions
   - Reference DOM IDs from templates in tests: `element(view, "#my-form")`
   - Never test raw HTML text — test element presence
   - Use `render_submit/2` and `render_change/2` for form tests
   ```elixir
   test "creates user", %{conn: conn} do
     {:ok, view, _html} = live(conn, ~p"/users/new")
     assert has_element?(view, "#user-form")

     view
     |> form("#user-form", user: %{name: "John", email: "john@example.com"})
     |> render_submit()

     assert_redirect(view, ~p"/users/1")
   end
   ```

2. **Controller Tests**
   - Use `Phoenix.ConnTest` for controller tests
   - Test both success and error responses
   - Test authentication redirects
   - Use `build_conn()` for unauthenticated, `log_in_user()` for authenticated

3. **Session Tests**
   - Initialize test sessions: `Phoenix.ConnTest.init_test_session(conn, %{})`
   - Set session data: `Plug.Conn.put_session(conn, :user_id, user.id)`
   - Test session fixation protection

4. **Channel Tests**
   - Use `Phoenix.ChannelTest` for channel tests
   - Test join permissions
   - Test broadcast reception

### Performance

1. **Rendering**
   - Use `async: true` in `render/3` for independent components
   - Avoid N+1 queries in LiveView `mount/3` — preload data
   - Use `Process.send_after/3` for debouncing events

2. **Static Assets**
   - Use `Phoenix.VerifiedRoutes` for static asset paths
   - Leverage digested assets in production
   - Use `Cache-Control` headers for static assets

3. **Connections**
   - Set `http_only` and `secure` flags on session cookies
   - Use `Plug.SSL` for HTTPS redirection in production
   - Configure `check_origin` for WebSocket security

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
- **critical**: Security vulnerability (CSRF bypass, session fixation, XSS), data loss risk
- **high**: Logic error, broken routing, missing authentication, significant performance issue
- **medium**: Maintainability issue, missing tests, suboptimal LiveView pattern
- **low**: Style inconsistency, missing documentation, or nitpick

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when Phoenix web layer files change:

```
Task: Review the following Phoenix diff using the review-phoenix skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Phoenix code
```
