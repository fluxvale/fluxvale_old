defmodule FluxVale.Clients.K8s.ClientTest do
  use ExUnit.Case, async: false

  import Mimic

  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias Kubereq.Kubeconfig.CurrentContext

  setup :set_mimic_global

  setup do
    original_config = Application.get_env(:flux_vale, :k8s, [])
    original_env = Application.get_env(:flux_vale, :env)

    on_exit(fn ->
      Application.put_env(:flux_vale, :k8s, original_config)
      Application.put_env(:flux_vale, :env, original_env)
    end)

    :ok
  end

  describe "start_link/1" do
    test "returns :ignore when enabled: false" do
      Application.put_env(:flux_vale, :k8s, enabled: false)
      assert :ignore = Client.start_link([])
    end

    test "starts GenServer when enabled" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      {:ok, pid} = start_supervised({Client, []})
      assert is_pid(pid)
      assert Process.alive?(pid)
    end
  end

  describe "enabled?/0" do
    test "returns false when client is not running" do
      Application.put_env(:flux_vale, :k8s, enabled: false)
      assert Client.enabled?() == false
    end

    test "returns true when client is running" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      start_supervised!({Client, []})
      assert Client.enabled?() == true
    end
  end

  describe "connected?/0" do
    test "returns false when client is not running" do
      Application.put_env(:flux_vale, :k8s, enabled: false)
      assert Client.connected?() == false
    end

    test "returns true when client has kubeconfig" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      start_supervised!({Client, []})
      assert Client.connected?() == true
    end
  end

  describe "kubeconfig/0" do
    test "returns error when client is not running" do
      Application.put_env(:flux_vale, :k8s, enabled: false)

      assert {:error, %Error{reason: :connection_error}} = Client.kubeconfig()
    end

    test "returns kubeconfig when client is running" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      start_supervised!({Client, []})
      assert {:ok, ^kubeconfig} = Client.kubeconfig()
    end
  end

  describe "reload/0" do
    test "returns error when client is not running" do
      Application.put_env(:flux_vale, :k8s, enabled: false)

      assert {:error, %Error{reason: :connection_error}} = Client.reload()
    end

    test "reloads kubeconfig successfully" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      start_supervised!({Client, []})
      assert :ok = Client.reload()
    end

    test "clears kubeconfig on reload failure" do
      kubeconfig = build_kubeconfig("test-cluster")
      mimic_kubeconfig_load(kubeconfig)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      start_supervised!({Client, []})

      assert {:ok, _kubeconfig} = Client.kubeconfig()

      mimic_kubeconfig_load_failure()

      assert {:error, %Error{reason: :connection_error}} = Client.reload()
      assert {:error, %Error{reason: :connection_error}} = Client.kubeconfig()
    end
  end

  describe "init/1" do
    test "stops GenServer when kubeconfig fails to load" do
      mimic_kubeconfig_load_failure()

      Application.put_env(:flux_vale, :k8s, enabled: true)

      assert {:stop, {:connection_error, %Error{reason: :connection_error}}} = Client.init([])
    end
  end

  describe "load_kubeconfig paths" do
    test "loads from file when kubeconfig_path exists" do
      kubeconfig = build_kubeconfig("file-cluster")

      Mimic.stub(Kubereq.Kubeconfig, :load, fn
        [{Kubereq.Kubeconfig.File, path: _path}, CurrentContext] ->
          kubeconfig

        _other ->
          build_kubeconfig("default")
      end)

      tmp_dir = System.tmp_dir!()
      kubeconfig_path = Path.join(tmp_dir, "test-kubeconfig-#{System.unique_integer()}")
      File.write!(kubeconfig_path, "dummy")

      try do
        Application.put_env(:flux_vale, :k8s, enabled: true, kubeconfig_path: kubeconfig_path)

        assert {:ok, %Client{kubeconfig: ^kubeconfig, enabled: true}} = Client.init([])
      after
        File.rm(kubeconfig_path)
      end
    end

    test "loads from base64 when kubeconfig_path does not exist" do
      kubeconfig = build_kubeconfig("base64-cluster")

      Mimic.stub(Kubereq.Kubeconfig, :load, fn
        [{Kubereq.Kubeconfig.File, path: path}, CurrentContext] ->
          tmp_dir = System.tmp_dir!()

          if String.starts_with?(path, tmp_dir) do
            kubeconfig
          else
            %Kubereq.Kubeconfig{current_context: nil, clusters: []}
          end

        _other ->
          build_kubeconfig("default")
      end)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: build_valid_base64_kubeconfig()
      )

      assert {:ok, %Client{kubeconfig: ^kubeconfig, enabled: true}} = Client.init([])
    end

    test "falls back to in-cluster when no path or base64" do
      kubeconfig = build_kubeconfig("in-cluster")

      Mimic.stub(Kubereq.Kubeconfig, :load, fn
        [Kubereq.Kubeconfig.ServiceAccount] -> kubeconfig
        _other -> build_kubeconfig("default")
      end)

      Mimic.stub(File, :exists?, fn
        "/var/run/secrets/kubernetes.io/serviceaccount/token" -> true
        _path -> false
      end)

      Application.put_env(:flux_vale, :k8s, enabled: true)

      assert {:ok, %Client{kubeconfig: ^kubeconfig, enabled: true}} = Client.init([])
    end

    test "returns error when no kubeconfig source available" do
      Mimic.stub(Kubereq.Kubeconfig, :load, fn _args -> %Kubereq.Kubeconfig{} end)
      Mimic.stub(File, :exists?, fn _path -> false end)

      Application.put_env(:flux_vale, :k8s, enabled: true)

      assert {:stop, {:connection_error, %Error{reason: :connection_error}}} = Client.init([])
    end

    test "handles invalid base64 gracefully" do
      Mimic.stub(Kubereq.Kubeconfig, :load, fn _args -> %Kubereq.Kubeconfig{} end)

      Application.put_env(:flux_vale, :k8s,
        enabled: true,
        kubeconfig_base64: "not-valid-base64!!!"
      )

      assert {:stop, {:connection_error, %Error{}}} = Client.init([])
    end

    test "prefers file path over base64 when file exists" do
      kubeconfig = build_kubeconfig("file-cluster")

      Mimic.stub(Kubereq.Kubeconfig, :load, fn
        [{Kubereq.Kubeconfig.File, path: _path}, CurrentContext] ->
          kubeconfig

        _other ->
          build_kubeconfig("default")
      end)

      tmp_dir = System.tmp_dir!()
      kubeconfig_path = Path.join(tmp_dir, "test-kubeconfig-priority-#{System.unique_integer()}")
      File.write!(kubeconfig_path, "dummy")

      try do
        Application.put_env(:flux_vale, :k8s,
          enabled: true,
          kubeconfig_path: kubeconfig_path,
          kubeconfig_base64: build_valid_base64_kubeconfig()
        )

        assert {:ok, %Client{kubeconfig: ^kubeconfig}} = Client.init([])
      after
        File.rm(kubeconfig_path)
      end
    end
  end

  describe "handle_call :kubeconfig" do
    test "returns error when kubeconfig is nil" do
      state = %Client{kubeconfig: nil, enabled: true}

      assert {:reply, {:error, %Error{reason: :connection_error}}, ^state} =
               Client.handle_call(:kubeconfig, self(), state)
    end
  end

  defp build_kubeconfig(cluster_name) do
    %Kubereq.Kubeconfig{
      current_context: cluster_name,
      clusters: [%{"name" => cluster_name}],
      contexts: [],
      users: [],
      current_cluster: nil,
      current_user: nil,
      current_namespace: nil,
      halted: false,
      assigns: %{}
    }
  end

  defp build_valid_base64_kubeconfig do
    Base.encode64("""
    apiVersion: v1
    clusters:
    - cluster:
        server: https://test-server:6443
      name: test-cluster
    contexts:
    - context:
        cluster: test-cluster
      name: test-cluster
    current-context: test-cluster
    """)
  end

  defp mimic_kubeconfig_load(kubeconfig) do
    Mimic.stub(Kubereq.Kubeconfig, :load, fn _args -> kubeconfig end)
  end

  defp mimic_kubeconfig_load_failure do
    Mimic.stub(Kubereq.Kubeconfig, :load, fn _args ->
      %Kubereq.Kubeconfig{current_context: nil, clusters: [], halted: true}
    end)
  end
end
