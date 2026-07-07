defmodule FluxVale.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use FluxVale.DataCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import FluxVale.DataCase

      alias FluxVale.Repo
    end
  end

  setup tags do
    FluxVale.DataCase.setup_sandbox(tags)
    :ok
  end

  @doc """
  Seeds a User with a valid, unique `username` (derived from the email when not
  supplied). Use this instead of `Ash.Seed.seed!(User, %{email: ...})`, which
  would violate the NOT NULL `username` column.
  """
  def build_user(attrs \\ %{}) do
    attrs = Map.new(attrs)

    email =
      Map.get(attrs, :email) ||
        "user#{System.unique_integer([:positive])}@example.com"

    username = Map.get(attrs, :username) || derive_username(email)

    Ash.Seed.seed!(FluxVale.Identity.User, Map.merge(attrs, %{email: email, username: username}))
  end

  defp derive_username(email) do
    base =
      email
      |> to_string()
      |> String.split("@", parts: 2)
      |> hd()
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9-]+/, "-")
      |> String.trim("-")

    # Guarantee a valid (>= 3 chars, unique) username regardless of the email.
    base = if String.length(base) < 3, do: "user", else: base
    suffix = [:positive] |> System.unique_integer() |> Integer.to_string()
    "#{String.slice(base, 0, 39 - String.length(suffix) - 1)}-#{suffix}"
  end

  @doc """
  Sets up the sandbox based on the test tags.
  """
  def setup_sandbox(tags) do
    pid = Sandbox.start_owner!(FluxVale.Repo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
