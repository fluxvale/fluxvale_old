defmodule FluxVale.Identity.SecretsTest do
  @moduledoc """
  Tests for the Secrets module.
  """
  use FluxVale.DataCase, async: true

  alias AshAuthentication.TokenResource.Verifier
  alias FluxVale.Identity.Secrets

  describe "secret_for/4" do
    test "returns token signing secret from environment variable" do
      # Set environment variable
      System.put_env("TOKEN_SIGNING_SECRET", "test-secret-from-env")

      assert {:ok, "test-secret-from-env"} =
               Secrets.secret_for(
                 Verifier,
                 nil,
                 [],
                 %{}
               )
    after
      # Clean up
      System.delete_env("TOKEN_SIGNING_SECRET")
    end

    test "returns token signing secret for TokenResource.Verifier" do
      assert {:ok, secret} =
               Secrets.secret_for(
                 Verifier,
                 nil,
                 [],
                 %{}
               )

      # Should return the development fallback secret
      assert is_binary(secret)
      assert secret =~ "development"
    end

    test "returns nil for other secret types" do
      assert {:ok, nil} =
               Secrets.secret_for(SomeOtherSecretType, nil, [], %{})
    end
  end
end
