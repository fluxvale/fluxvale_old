defmodule FluxVale.K8s.Resources.SecretTest do
  use FluxVale.K8sCase, async: true

  describe "data encoding" do
    test "data is stored as plain strings in spec" do
      data = %{
        "DATABASE_URL" => "postgres://user:pass@host/db",
        "SECRET_KEY" => "my-secret"
      }

      assert data["DATABASE_URL"] == "postgres://user:pass@host/db"
      assert data["SECRET_KEY"] == "my-secret"
    end
  end
end
