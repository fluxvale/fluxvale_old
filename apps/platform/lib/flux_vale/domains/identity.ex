defmodule FluxVale.Identity do
  @moduledoc """
  Identity domain for user management and authentication.
  """

  use Ash.Domain,
    otp_app: :flux_vale

  alias FluxVale.Identity.Token

  require Ash.Query

  resources do
    resource Token
    resource FluxVale.Identity.User
  end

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
