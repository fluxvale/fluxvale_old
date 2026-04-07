defmodule FluxVale.Identity.SecretsTest do
  @moduledoc """
  Tests for the Secrets module.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Identity.Secrets

  describe "secret_for/4" do
    test "returns token signing secret from environment variable" do
      # Set environment variable
      System.put_env("TOKEN_SIGNING_SECRET", "test-secret-from-env")

      assert {:ok, "test-secret-from-env"} =
               Secrets.secret_for(
                 [:authentication, :tokens, :signing_secret],
                 nil,
                 [],
                 %{}
               )
    after
      # Clean up
      System.delete_env("TOKEN_SIGNING_SECRET")
    end

    test "returns token signing secret for tokens signing_secret path" do
      assert {:ok, secret} =
               Secrets.secret_for(
                 [:authentication, :tokens, :signing_secret],
                 nil,
                 [],
                 %{}
               )

      # Should return the development fallback secret
      assert is_binary(secret)
      assert secret =~ "development"
    end

    test "returns error for other secret types" do
      assert :error =
               Secrets.secret_for([:other, :secret], nil, [], %{})
    end
  end
end
