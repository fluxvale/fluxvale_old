defmodule FluxVale.Clients.K8s.StorageIntegrationTest do
  @moduledoc """
  Storage resources integration tests.

  Tests PVC and Secret lifecycle operations.
  """

  use FluxVale.Clients.K8sCase, async: false

  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.Clients.K8s.Resources.Secret

  @tag :k8s_integration
  test "creates PVC and waits for binding", %{conn: conn, namespace: ns} do
    pvc_name = "test-storage"

    # Create PVC
    {:ok, created} =
      PersistentVolumeClaim.create(conn, ns, pvc_name, %{
        size: "1Gi",
        access_mode: "ReadWriteOnce"
      })

    assert created["metadata"]["name"] == pvc_name
    assert created["spec"]["accessModes"] == ["ReadWriteOnce"]
    assert get_in(created, ["spec", "resources", "requests", "storage"]) == "1Gi"

    # Register cleanup to run even if test fails
    on_exit(fn ->
      PersistentVolumeClaim.delete(conn, ns, pvc_name)
    end)

    # Wait for binding
    :ok = PersistentVolumeClaim.wait_for_bound(conn, ns, pvc_name, timeout_ms: 30_000)

    # Verify bound status
    {:ok, status} = PersistentVolumeClaim.status(conn, ns, pvc_name)
    assert status == "Bound"
  end

  @tag :k8s_integration
  test "creates, gets, and deletes secret with data", %{conn: conn, namespace: ns} do
    secret_name = "test-credentials"

    data = %{
      "DATABASE_URL" => "postgres://user:pass@localhost/mydb",
      "SECRET_KEY" => "my-super-secret-key"
    }

    # Create secret
    {:ok, created} = Secret.create(conn, ns, secret_name, data)
    assert created["metadata"]["name"] == secret_name
    assert created["type"] == "Opaque"

    # Data is base64 encoded in the response
    encoded_data = created["data"]
    assert encoded_data["DATABASE_URL"] != data["DATABASE_URL"]
    assert is_binary(encoded_data["DATABASE_URL"])

    # Verify exists
    assert {:ok, true} = Secret.exists?(conn, ns, secret_name)

    # Get and decode data
    {:ok, decoded} = Secret.get_data(conn, ns, secret_name)
    assert decoded["DATABASE_URL"] == data["DATABASE_URL"]
    assert decoded["SECRET_KEY"] == data["SECRET_KEY"]

    # Upsert secret
    updated_data = Map.put(data, "NEW_KEY", "new-value")
    {:ok, _updated} = Secret.upsert(conn, ns, secret_name, updated_data)

    {:ok, updated_decoded} = Secret.get_data(conn, ns, secret_name)
    assert updated_decoded["NEW_KEY"] == "new-value"

    # Delete
    :ok = Secret.delete(conn, ns, secret_name)
    assert {:ok, false} = Secret.exists?(conn, ns, secret_name)
  end

  @tag :k8s_integration
  test "PVC can be resized (grow only)", %{conn: conn, namespace: ns} do
    pvc_name = "resize-test"

    # Create 500Mi PVC
    {:ok, _created} =
      PersistentVolumeClaim.create(conn, ns, pvc_name, %{
        size: "500Mi"
      })

    # Register cleanup to run even if test fails
    on_exit(fn ->
      PersistentVolumeClaim.delete(conn, ns, pvc_name)
    end)

    :ok = PersistentVolumeClaim.wait_for_bound(conn, ns, pvc_name, timeout_ms: 30_000)

    # Resize to 1Gi
    {:ok, resized} =
      PersistentVolumeClaim.upsert(conn, ns, pvc_name, %{
        size: "1Gi"
      })

    new_size = get_in(resized, ["spec", "resources", "requests", "storage"])
    assert new_size == "1Gi"
  end
end
