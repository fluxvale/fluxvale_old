defmodule FluxVale.K8s.ConnectionTest do
  @moduledoc """
  Basic connectivity tests for the K8s client.

  Verifies the client can connect to the cluster and perform basic operations.
  """

  use FluxVale.K8sCase, async: false

  alias FluxVale.K8s.Client
  alias FluxVale.K8s.Resources.Namespace

  @tag :k8s_integration
  test "client connects to cluster and returns kubeconfig" do
    assert {:ok, kubeconfig} = Client.kubeconfig()
    assert kubeconfig.current_context
    assert kubeconfig.halted == false
  end

  @tag :k8s_integration
  test "client reports enabled and connected status" do
    assert Client.enabled?() == true
    assert Client.connected?() == true
  end

  @tag :k8s_integration
  test "can list namespaces" do
    {:ok, kubeconfig} = Client.kubeconfig()

    assert {:ok, namespaces} = Namespace.list(kubeconfig)
    assert is_list(namespaces)

    # Should have at least the default namespaces
    names = Enum.map(namespaces, & &1["metadata"]["name"])
    assert "default" in names
    assert "kube-system" in names
  end
end
