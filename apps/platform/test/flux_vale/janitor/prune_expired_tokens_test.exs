defmodule FluxVale.Janitor.PruneExpiredTokensTest do
  use FluxVale.DataCase, async: true

  import Ecto.Query

  alias FluxVale.Identity.Token
  alias FluxVale.Janitor.PruneExpiredTokens
  alias FluxVale.Repo

  describe "perform/1" do
    test "prunes expired tokens and returns count" do
      expired = seed_token(expires_at: hours_from_now(-1))
      unexpired = seed_token(expires_at: hours_from_now(1))

      assert {:ok, 1} = PruneExpiredTokens.perform(%Oban.Job{})

      refute token_exists?(expired.jti)
      assert token_exists?(unexpired.jti)
    end

    test "returns {:ok, 0} when nothing to prune" do
      _unexpired = seed_token(expires_at: hours_from_now(1))

      assert {:ok, 0} = PruneExpiredTokens.perform(%Oban.Job{})
    end
  end

  defp token_exists?(jti) do
    query = from(t in "tokens", where: t.jti == ^jti)
    Repo.exists?(query)
  end

  defp seed_token(attrs) do
    defaults = %{
      jti: "jti-#{System.unique_integer([:positive])}",
      subject: "user-test",
      purpose: "user",
      expires_at: hours_from_now(1)
    }

    Ash.Seed.seed!(Token, Map.merge(defaults, Map.new(attrs)))
  end

  defp hours_from_now(hours) do
    DateTime.add(DateTime.utc_now(), hours * 3600, :second)
  end
end
