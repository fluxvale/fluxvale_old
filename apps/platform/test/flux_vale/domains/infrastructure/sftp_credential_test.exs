defmodule FluxVale.Infrastructure.SftpCredentialTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod
  alias FluxVale.Infrastructure.SftpCredential

  setup_all do
    Mimic.copy(Client)
    Mimic.copy(Secret)
    Mimic.copy(SftpGo)
    :ok
  end

  setup do
    user = build_user(%{email: "sftp@example.com"})

    cluster =
      Cluster.create!(
        %{
          name: "SFTP Test Cluster",
          slug: "sftp-test-cluster",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1"
        },
        actor: user
      )

    stub(Client, :kubeconfig, fn ->
      {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
    end)

    {:ok, cluster: cluster, user: user}
  end

  defp create_deployed_pod(cluster, user) do
    pod =
      Pod.create!(
        %{
          name: "SFTP Pod",
          cluster_id: cluster.id,
          image: "nginx:alpine",
          port: 80,
          storage_gb: 5
        },
        actor: user
      )

    {:ok, _result} =
      Pod.update_status(pod, %{status: :deploying, namespace: "app-sftp-ns"}, actor: user)

    Pod.get_by_id!(pod.id, authorize?: false)
  end

  defp enable_sftp(pod, user) do
    SftpCredential
    |> Ash.Changeset.for_create(:enable, %{pod_id: pod.id}, actor: user)
    |> Ash.create!()
  end

  describe "enable (POST /pods/:pod_id/sftp)" do
    test "provisions gateway user + Secret and returns credentials", %{
      cluster: cluster,
      user: user
    } do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 42}} end)
      expect(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      result = enable_sftp(pod, user)
      expected_host = Application.get_env(:flux_vale, :sftp_go, [])[:gateway_host] || "localhost"

      assert result.sftpgo_user_id == 42
      assert result.__metadata__.sftp_credentials.username == SftpGo.gateway_username(pod.id)
      assert result.__metadata__.sftp_credentials.hostname == expected_host
      assert is_binary(result.__metadata__.sftp_credentials.password)

      assert Pod.get_by_id!(pod.id, authorize?: false).sftp_enabled
    end

    test "returns error when gateway user creation fails", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      error = %FluxVale.Clients.SftpGo.Error{status: 500, message: "gateway down", body: nil}

      expect(SftpGo, :create_user, fn _client, _payload -> {:error, error} end)

      assert {:error, _error} =
               SftpCredential
               |> Ash.Changeset.for_create(:enable, %{pod_id: pod.id}, actor: user)
               |> Ash.create()

      refute Pod.get_by_id!(pod.id, authorize?: false).sftp_enabled
    end

    test "returns error when cred Secret write fails after gateway user is created", %{
      cluster: cluster,
      user: user
    } do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 50}} end)

      expect(Secret, :create, fn _kubeconfig, _ns, _name, _data ->
        {:error, %Error{status_code: 500, message: "K8s API down", reason: :api_error}}
      end)

      assert {:error, _error} =
               SftpCredential
               |> Ash.Changeset.for_create(:enable, %{pod_id: pod.id}, actor: user)
               |> Ash.create()
    end

    test "non-owner cannot enable SFTP", %{cluster: cluster, user: owner} do
      pod = create_deployed_pod(cluster, owner)

      other_user = build_user(%{email: "intruder@example.com"})

      assert {:error, _error} =
               SftpCredential
               |> Ash.Changeset.for_create(:enable, %{pod_id: pod.id}, actor: other_user)
               |> Ash.create()
    end

    test "returns error when SFTP is already enabled", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 60}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      enable_sftp(pod, user)

      assert {:error, _error} =
               SftpCredential
               |> Ash.Changeset.for_create(:enable, %{pod_id: pod.id}, actor: user)
               |> Ash.create()
    end
  end

  describe "rotate (PATCH /pods/:pod_id/sftp)" do
    test "updates the gateway user and returns new credentials", %{
      cluster: cluster,
      user: user
    } do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 7}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      credential = enable_sftp(pod, user)

      expect(Secret, :get_data, fn _kubeconfig, _ns, _name ->
        {:ok, %{"SFTPGO_USER_ID" => "7", "SFTPGO_SIDECAR_PASSWORD" => "sidepw"}}
      end)

      expect(SftpGo, :update_user, fn _client, 7, _payload -> {:ok, %{}} end)

      result =
        credential
        |> Ash.Changeset.for_update(:rotate, %{}, actor: user)
        |> Ash.update!()

      assert result.__metadata__.sftp_credentials.username == SftpGo.gateway_username(pod.id)
      assert is_binary(result.__metadata__.sftp_credentials.password)
    end

    test "returns error when gateway update fails", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 8}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      credential = enable_sftp(pod, user)

      expect(Secret, :get_data, fn _kubeconfig, _ns, _name ->
        {:ok, %{"SFTPGO_USER_ID" => "8", "SFTPGO_SIDECAR_PASSWORD" => "sidepw"}}
      end)

      gateway_error = %FluxVale.Clients.SftpGo.Error{
        status: 500,
        message: "gateway down",
        body: nil
      }

      expect(SftpGo, :update_user, fn _client, 8, _payload -> {:error, gateway_error} end)

      assert {:error, _error} =
               credential
               |> Ash.Changeset.for_update(:rotate, %{}, actor: user)
               |> Ash.update()
    end
  end

  describe "disable (DELETE /pods/:pod_id/sftp)" do
    test "deletes the gateway user + Secret and clears sftp_enabled", %{
      cluster: cluster,
      user: user
    } do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 9}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      credential = enable_sftp(pod, user)

      expect(SftpGo, :delete_user, fn _client, 9 -> :ok end)
      expect(Secret, :delete, fn _kubeconfig, _ns, _name -> :ok end)

      assert :ok =
               credential
               |> Ash.Changeset.for_destroy(:disable, %{}, actor: user)
               |> Ash.destroy!()

      assert Pod.get_by_id!(pod.id, authorize?: false).sftp_enabled == false
    end

    test "tolerates a missing credential Secret", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 11}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      credential = enable_sftp(pod, user)

      expect(SftpGo, :delete_user, fn _client, 11 -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _ns, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      assert :ok =
               credential
               |> Ash.Changeset.for_destroy(:disable, %{}, actor: user)
               |> Ash.destroy!()

      assert Pod.get_by_id!(pod.id, authorize?: false).sftp_enabled == false
    end

    test "returns error when gateway user deletion fails", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 12}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      credential = enable_sftp(pod, user)

      gateway_error = %FluxVale.Clients.SftpGo.Error{
        status: 500,
        message: "gateway down",
        body: nil
      }

      expect(SftpGo, :delete_user, fn _client, 12 -> {:error, gateway_error} end)

      assert {:error, _error} =
               credential
               |> Ash.Changeset.for_destroy(:disable, %{}, actor: user)
               |> Ash.destroy()

      assert Pod.get_by_id!(pod.id, authorize?: false).sftp_enabled
    end
  end

  describe "by_pod (GET /pods/:pod_id/sftp)" do
    test "fetches the credential for a pod", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      expect(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 20}} end)
      stub(Secret, :create, fn _kubeconfig, _ns, _name, _data -> {:ok, %{}} end)

      enable_sftp(pod, user)

      result = SftpCredential.by_pod!(pod.id, actor: user)

      assert result.sftpgo_user_id == 20
      assert result.pod_id == pod.id
    end

    test "returns not found when SFTP is not enabled", %{cluster: cluster, user: user} do
      pod = create_deployed_pod(cluster, user)

      assert {:error, _error} = SftpCredential.by_pod(pod.id, actor: user)
    end
  end
end
