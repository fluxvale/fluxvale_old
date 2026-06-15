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
  `init/1` callback. Writes go through `GenServer.call` so the GenServer
  can monitor the caller's PID — if the request process dies before
  `take/0`, the `:DOWN` handler cleans up the orphaned entry. Reads
  (`take/0`, `delete/0`) hit ETS directly since the table is public.
  """

  use GenServer

  @table :oidc_id_tokens

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  # coveralls-ignore-start - called by supervisor during app startup, before coverage tracking
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  # coveralls-ignore-stop

  @doc """
  Stores the ID token for the current process.

  Routed through the GenServer so the caller's PID can be monitored.
  If the caller dies before `take/0` is called, the `:DOWN` handler
  removes the orphaned entry.
  """
  @spec put(String.t()) :: :ok
  def put(id_token) do
    GenServer.call(__MODULE__, {:put, self(), id_token})
  end

  @doc "Retrieves and removes the ID token for the current process."
  @spec take :: String.t() | nil
  def take do
    case :ets.take(@table, self()) do
      [{_pid, id_token, _ref}] -> id_token
      [] -> nil
    end
  end

  @doc "Removes the ID token for the current process without returning it."
  @spec delete :: true
  def delete do
    :ets.delete(@table, self())
  end

  @impl GenServer
  # coveralls-ignore-start - init runs during supervised app startup, before coverage tracking
  def init(_opts) do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:set, :public, :named_table])
    end

    {:ok, %{}}
  end

  # coveralls-ignore-stop

  @impl GenServer
  def handle_call({:put, pid, id_token}, _from, state) do
    ref = Process.monitor(pid)
    :ets.insert(@table, {pid, id_token, ref})
    {:reply, :ok, state}
  end

  def handle_call(:sync, _from, state) do
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    :ets.delete(@table, pid)
    {:noreply, state}
  end
end
