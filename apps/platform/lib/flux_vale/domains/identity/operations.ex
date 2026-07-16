defmodule FluxVale.Identity.Operations do
  @moduledoc """
  Identity operations: token lifecycle management.

  These are the system-facing entry points for maintenance tasks.
  The `FluxVale.Identity` domain exposes them as `defdelegate`s so it stays a
  clean interface — the orchestration lives here.

  All operations run with `authorize?: false` (mirrors the `Billing.Operations`
  pattern): the token janitor is an internal system process, not actor-driven.
  """

  alias FluxVale.Identity.Token

  require Ash.Query

  @doc """
  Deletes all token records whose `expires_at` is in the past.

  Returns `{:ok, count}` where `count` is the number of deleted records.
  Uses the `:read_expired` action provided by `AshAuthentication.TokenResource`.
  """
  @spec prune_expired_tokens(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def prune_expired_tokens(opts \\ []) do
    opts = Keyword.put(opts, :return_records?, true)

    result =
      Token
      |> Ash.Query.for_read(:read_expired, %{})
      |> Ash.bulk_destroy(:destroy, %{}, opts)

    case result do
      %Ash.BulkResult{status: :success, records: records} ->
        {:ok, length(records)}

      # coveralls-ignore-start - defensive: bulk_destroy failure requires DB-level fault
      %Ash.BulkResult{errors: errors} ->
        {:error, errors}
        # coveralls-ignore-stop
    end
  end
end
