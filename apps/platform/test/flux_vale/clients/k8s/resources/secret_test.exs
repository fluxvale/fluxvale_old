defmodule FluxVale.Clients.K8s.Resources.SecretTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Secret

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates opaque secret with string data", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "v1"
        assert manifest["kind"] == "Secret"
        assert manifest["metadata"]["name"] == "my-secret"
        assert manifest["type"] == "Opaque"

        # Data should be base64 encoded in the manifest
        assert manifest["data"]["DATABASE_URL"] == Base.encode64("postgres://localhost")
        assert manifest["data"]["API_KEY"] == Base.encode64("secret123")

        {:ok, %{status: 201, body: manifest}}
      end)

      data = %{"DATABASE_URL" => "postgres://localhost", "API_KEY" => "secret123"}
      assert {:ok, secret} = Secret.create(kubeconfig, ns, "my-secret", data)
      assert secret["metadata"]["name"] == "my-secret"
    end

    test "creates secret with binary data", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["type"] == "Opaque"
        # Binary data is also base64 encoded
        assert manifest["data"]["binary-data"] == Base.encode64(<<0, 1, 2, 3>>)
        {:ok, %{status: 201, body: manifest}}
      end)

      data = %{"binary-data" => <<0, 1, 2, 3>>}
      assert {:ok, _result} = Secret.create(kubeconfig, ns, "binary-secret", data)
    end

    test "returns ok when secret already exists", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-secret"}}}}
      end)

      assert {:ok, _result} =
               Secret.create(kubeconfig, ns, "existing-secret", %{"key" => "value"})
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      assert {:error, %Error{reason: :forbidden}} =
               Secret.create(kubeconfig, ns, "forbidden-secret", %{"key" => "value"})
    end
  end

  describe "get/3" do
    test "returns secret on success", %{kubeconfig: kubeconfig, namespace: ns} do
      secret = %{
        "metadata" => %{"name" => "my-secret", "namespace" => ns},
        "type" => "Opaque",
        # base64 encoded "value"
        "data" => %{"KEY" => "dmFsdWU="}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-secret" ->
        {:ok, %{status: 200, body: secret}}
      end)

      assert {:ok, got} = Secret.get(kubeconfig, ns, "my-secret")
      assert got["metadata"]["name"] == "my-secret"
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-secret" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Secret.get(kubeconfig, ns, "missing-secret")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-secret" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Secret.get(kubeconfig, ns, "error-secret")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "unreachable-secret" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Secret.get(kubeconfig, ns, "unreachable-secret")
    end
  end

  describe "upsert/4" do
    test "updates secret data", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["name"] == "my-secret"
        assert manifest["data"]["NEW_KEY"] == Base.encode64("new_value")
        {:ok, %{status: 200, body: manifest}}
      end)

      assert {:ok, _result} =
               Secret.upsert(kubeconfig, ns, "my-secret", %{"NEW_KEY" => "new_value"})
    end
  end

  describe "delete/3" do
    test "deletes secret successfully", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "my-secret" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Secret.delete(kubeconfig, ns, "my-secret")
    end

    test "returns ok when deletion initiated (202)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "terminating-secret" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Secret.delete(kubeconfig, ns, "terminating-secret")
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "missing-secret" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Secret.delete(kubeconfig, ns, "missing-secret")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "error-secret" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Secret.delete(kubeconfig, ns, "error-secret")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "unreachable-secret" ->
        {:error, %{reason: :timeout}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Secret.delete(kubeconfig, ns, "unreachable-secret")
    end
  end

  describe "get_data/3" do
    test "returns decoded secret data", %{kubeconfig: kubeconfig, namespace: ns} do
      secret = %{
        "metadata" => %{"name" => "my-secret"},
        "data" => %{
          "USERNAME" => Base.encode64("admin"),
          "PASSWORD" => Base.encode64("secret123")
        }
      }

      expect(Kubereq, :get, fn _req, ^ns, "my-secret" ->
        {:ok, %{status: 200, body: secret}}
      end)

      assert {:ok, decoded} = Secret.get_data(kubeconfig, ns, "my-secret")
      assert decoded["USERNAME"] == "admin"
      assert decoded["PASSWORD"] == "secret123"
    end

    test "returns empty map for secret with no data", %{kubeconfig: kubeconfig, namespace: ns} do
      secret = %{
        "metadata" => %{"name" => "empty-secret"},
        "data" => nil
      }

      expect(Kubereq, :get, fn _req, ^ns, "empty-secret" ->
        {:ok, %{status: 200, body: secret}}
      end)

      assert {:ok, decoded} = Secret.get_data(kubeconfig, ns, "empty-secret")
      assert decoded == %{}
    end

    test "returns error when secret not found", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, ^ns, "missing-secret" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Secret.get_data(kubeconfig, ns, "missing-secret")
    end

    test "returns error on invalid base64 data", %{kubeconfig: kubeconfig, namespace: ns} do
      secret = %{
        "metadata" => %{"name" => "bad-secret"},
        "data" => %{"KEY" => "not-valid-base64!!!"}
      }

      expect(Kubereq, :get, fn _req, ^ns, "bad-secret" ->
        {:ok, %{status: 200, body: secret}}
      end)

      assert {:error, %Error{reason: :validation_error}} =
               Secret.get_data(kubeconfig, ns, "bad-secret")
    end
  end

  describe "exists?/3" do
    test "returns {:ok, true} when secret exists", %{kubeconfig: kubeconfig, namespace: ns} do
      secret = %{
        "metadata" => %{"name" => "existing-secret"},
        "data" => %{}
      }

      expect(Kubereq, :get, fn _req, ^ns, "existing-secret" ->
        {:ok, %{status: 200, body: secret}}
      end)

      assert {:ok, true} = Secret.exists?(kubeconfig, ns, "existing-secret")
    end

    test "returns {:ok, false} when secret not found", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, ^ns, "missing-secret" ->
        {:ok, %{status: 404}}
      end)

      assert {:ok, false} = Secret.exists?(kubeconfig, ns, "missing-secret")
    end

    test "returns error on connection errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, ^ns, "error-secret" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{}} = Secret.exists?(kubeconfig, ns, "error-secret")
    end
  end
end
