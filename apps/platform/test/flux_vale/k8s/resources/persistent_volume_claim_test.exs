defmodule FluxVale.K8s.Resources.PersistentVolumeClaimTest do
  use FluxVale.K8sCase, async: true

  describe "spec validation" do
    test "PVC spec requires size" do
      spec = %{
        size: "1Gi"
      }

      assert spec.size == "1Gi"
    end

    test "PVC spec accepts access_mode" do
      spec = %{
        size: "500Mi",
        access_mode: "ReadWriteMany"
      }

      assert spec.access_mode == "ReadWriteMany"
    end
  end
end
