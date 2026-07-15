defmodule FluxVale.Janitor.PruneExpiredTokens do
  @moduledoc """
  Periodic Oban job that prunes expired rows from the `tokens` table.

  Scheduled daily at 03:00 UTC via `Oban.Plugins.Cron`.
  Business logic lives on `FluxVale.Identity.prune_expired_tokens/1`.
  """

  use Oban.Worker, queue: :janitor, max_attempts: 3

  alias FluxVale.Identity

  @impl Oban.Worker
  def perform(_job) do
    Identity.prune_expired_tokens(authorize?: false)
  end
end
