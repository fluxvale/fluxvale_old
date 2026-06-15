defmodule FluxVale.Identity.OidcTokenStore do
  @moduledoc """
  Supervised ETS-backed store for passing the OIDC ID token from the
  registration change to the AuthPlug callback.

  AshAuthentication's OIDC callback invokes `handle_success/4` in AuthPlug
  without passing `oauth_tokens`, but we need the ID token for RP-initiated
  logout. This module provides an explicit, inspectable side channel keyed
  by the request process's PID.

  Lifecycle:
  1. `SetUserFromOidc` calls `put/1` in an `after_action` hook (post-commit)
  2. `AuthPlug.handle_success/4` calls `take/0` to retrieve and remove it
  3. `AuthPlug.handle_failure/4` calls `delete/0` to clean up on failure

  The table is created as a `:public, :named_table` in the GenServer's
  `init/1` callback. All read/write operations hit ETS directly (no
  GenServer bottleneck) since the table is public.
  """

  use GenServer

  @table :oidc_id_tokens

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc "Stores the ID token for the current process."
  @spec put(String.t()) :: true
  def put(id_token) do
    :ets.insert(@table, {self(), id_token})
  end

  @doc "Retrieves and removes the ID token for the current process."
  @spec take :: String.t() | nil
  def take do
    case :ets.take(@table, self()) do
      [{_pid, id_token}] -> id_token
      [] -> nil
    end
  end

  @doc "Removes the ID token for the current process without returning it."
  @spec delete :: true
  def delete do
    :ets.delete(@table, self())
  end

  @impl GenServer
  def init(_opts) do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:set, :public, :named_table])
    end

    {:ok, %{}}
  end
end
