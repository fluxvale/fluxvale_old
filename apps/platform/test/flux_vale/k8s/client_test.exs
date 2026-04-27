defmodule FluxVale.Clients.K8s.ClientTest do
  use ExUnit.Case, async: true

  alias FluxVale.Clients.K8s.Client

  describe "start_link/1" do
    test "returns :ignore when enabled: false" do
      # In test environment, enabled is false, so start_link should return :ignore
      assert :ignore = Client.start_link([])
    end
  end

  describe "enabled?/0" do
    test "returns false in test environment" do
      assert Client.enabled?() == false
    end
  end

  describe "connected?/0" do
    test "returns false when client is not enabled" do
      assert Client.connected?() == false
    end
  end

  describe "kubeconfig/0" do
    test "returns error when client is not enabled" do
      assert {:error, %FluxVale.Clients.K8s.Error{reason: :connection_error}} =
               Client.kubeconfig()
    end
  end
end
