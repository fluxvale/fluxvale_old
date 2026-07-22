defmodule FluxVale.Accounts.Operations do
  @moduledoc """
  Operations for the Accounts domain.

  System-facing entry points for organization lookups. Runs with
  `authorize?: false` because callers are background machinery (webhooks,
  metering) that have no actor in scope.

  Per AGENTS.md, new Accounts operations live here rather than as inline
  `def`s on the legacy `FluxVale.Accounts` module — `provision_personal_org/1`
  is the only legacy exception.
  """

  alias FluxVale.Accounts.Organization

  require Ash.Query

  @doc """
  Looks up the personal Organization owned by `user_id`.

  Returns `{:ok, org}` if the user owns at least one org, or `:none` if not.
  Mirrors the read half of `FluxVale.Accounts.provision_personal_org/1` but
  keyed by user id (rather than a User struct) for webhook contexts where only
  the id is available (e.g. Dodo webhook metadata).

  System operation — runs with `authorize?: false`.
  """
  @spec personal_org_for_user(String.t()) :: {:ok, Organization.t()} | :none
  def personal_org_for_user(user_id) when is_binary(user_id) do
    query =
      Organization
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(memberships.user_id == ^user_id and memberships.role == :owner)
      |> Ash.Query.limit(1)

    case Ash.read!(query, authorize?: false) do
      [org | _rest] -> {:ok, org}
      [] -> :none
    end
  end
end
