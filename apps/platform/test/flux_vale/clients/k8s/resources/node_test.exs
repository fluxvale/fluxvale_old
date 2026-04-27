defmodule FluxVale.Clients.K8s.Resources.NodeTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Node

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    kubeconfig = %{current_context: "test", clusters: [], users: [], contexts: []}
    {:ok, kubeconfig: kubeconfig}
  end

  describe "list/1" do
    test "returns list of nodes on success", %{kubeconfig: kubeconfig} do
      items = [
        %{"metadata" => %{"name" => "node-1"}, "status" => %{}},
        %{"metadata" => %{"name" => "node-2"}, "status" => %{}}
      ]

      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 200, body: %{"items" => items}}}
      end)

      assert {:ok, nodes} = Node.list(kubeconfig)
      assert length(nodes) == 2
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      assert {:error, %Error{reason: :forbidden}} = Node.list(kubeconfig)
    end

    test "returns error on connection failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} = Node.list(kubeconfig)
    end
  end

  describe "get/2" do
    test "returns node on success", %{kubeconfig: kubeconfig} do
      node = %{
        "metadata" => %{"name" => "node-1"},
        "status" => %{"allocatable" => %{"cpu" => "4", "memory" => "8192Mi"}}
      }

      expect(Kubereq, :get, fn _req, "node-1" ->
        {:ok, %{status: 200, body: node}}
      end)

      assert {:ok, got} = Node.get(kubeconfig, "node-1")
      assert got["metadata"]["name"] == "node-1"
    end

    test "returns not_found error for 404", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "missing" ->
        {:ok, %{status: 404, body: %{}}}
      end)

      assert {:error, %Error{reason: :not_found}} = Node.get(kubeconfig, "missing")
    end
  end

  describe "capacity/1" do
    test "aggregates CPU and memory across all nodes", %{kubeconfig: kubeconfig} do
      nodes = [
        %{
          "status" => %{
            "allocatable" => %{"cpu" => "4", "memory" => "8192Mi"}
          }
        },
        %{
          "status" => %{
            "allocatable" => %{"cpu" => "2", "memory" => "4096Mi"}
          }
        }
      ]

      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 200, body: %{"items" => nodes}}}
      end)

      assert {:ok, %{cpu: cpu, memory: memory}} = Node.capacity(kubeconfig)
      assert Decimal.equal?(cpu, Decimal.new("6"))
      assert memory == 12_288
    end

    test "returns zero capacity for empty cluster", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 200, body: %{"items" => []}}}
      end)

      assert {:ok, %{cpu: cpu, memory: memory}} = Node.capacity(kubeconfig)
      assert Decimal.equal?(cpu, Decimal.new(0))
      assert memory == 0
    end

    test "returns error on list failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} = Node.capacity(kubeconfig)
    end
  end

  describe "parse_cpu/1" do
    test "parses whole cores" do
      assert "4"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("4"))

      assert "8"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("8"))

      assert "1"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("1"))
    end

    test "parses millicores" do
      assert "500m"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("0.5"))

      assert "100m"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("0.1"))

      assert "1500m"
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new("1.5"))
    end

    test "returns 0 for nil" do
      assert nil
             |> Node.parse_cpu()
             |> Decimal.equal?(Decimal.new(0))
    end
  end

  describe "parse_memory/1" do
    test "parses MiB" do
      assert Node.parse_memory("8192Mi") == 8192
      assert Node.parse_memory("1024Mi") == 1024
      assert Node.parse_memory("0Mi") == 0
    end

    test "parses GiB to MiB" do
      assert Node.parse_memory("8Gi") == 8192
      assert Node.parse_memory("1Gi") == 1024
      assert Node.parse_memory("16Gi") == 16_384
    end

    test "parses KiB to MiB" do
      assert Node.parse_memory("1024Ki") == 1
      assert Node.parse_memory("8192Ki") == 8
      assert Node.parse_memory("1048576Ki") == 1024
    end

    test "parses TiB to MiB" do
      assert Node.parse_memory("1Ti") == 1_048_576
      assert Node.parse_memory("2Ti") == 2_097_152
    end

    test "parses PiB to MiB" do
      assert Node.parse_memory("1Pi") == 1_073_741_824
    end

    test "parses EiB to MiB" do
      assert Node.parse_memory("1Ei") == 1_099_511_627_776
    end

    test "truncates sub-MiB KiB values to 0" do
      assert Node.parse_memory("512Ki") == 0
      assert Node.parse_memory("1Ki") == 0
    end

    test "returns 0 for nil" do
      assert Node.parse_memory(nil) == 0
    end

    test "returns 0 for malformed input" do
      assert Node.parse_memory("abcMi") == 0
      assert Node.parse_memory("") == 0
      assert Node.parse_memory("not-a-number") == 0
    end
  end

  describe "integration tests" do
    @tag :k8s_integration
    test "lists real nodes from kind cluster", %{conn: conn} do
      assert {:ok, nodes} = Node.list(conn)
      refute Enum.empty?(nodes)
    end

    @tag :k8s_integration
    test "returns non-zero capacity for kind cluster", %{conn: conn} do
      assert {:ok, %{cpu: cpu, memory: memory}} = Node.capacity(conn)
      assert Decimal.compare(cpu, Decimal.new(0)) == :gt
      assert memory > 0
    end
  end
end
