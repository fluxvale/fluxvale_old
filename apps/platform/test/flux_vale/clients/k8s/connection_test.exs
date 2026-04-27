defmodule FluxVale.Clients.K8s.ConnectionTest do
  @moduledoc """
  Basic connectivity tests for the K8s client.

  Verifies the client can connect to the cluster and perform basic operations.
  """

  use FluxVale.Clients.K8sCase, async: false

  alias FluxVale.Clients.K8s.Resources.Namespace

  @tag :k8s_integration
  test "client connects to cluster and returns kubeconfig", %{conn: kubeconfig} do
    assert kubeconfig.current_context
    assert kubeconfig.clusters != []
  end

  @tag :k8s_integration
  test "can list namespaces", %{conn: kubeconfig} do
    assert {:ok, namespaces} = Namespace.list(kubeconfig)
    assert is_list(namespaces)

    # Should have at least the default namespaces
    names = Enum.map(namespaces, & &1["metadata"]["name"])
    assert "default" in names
    assert "kube-system" in names
  end
end
