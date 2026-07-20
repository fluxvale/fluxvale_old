defmodule FluxVale.Clients.SftpGoTest do
  use ExUnit.Case, async: true
  use Mimic

  alias FluxVale.Clients.SftpGo
  alias FluxVale.Clients.SftpGo.Error

  @pod_id "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
  @base_url "http://sftpgo-gateway.platform.svc:8080"

  describe "identity mapping (pure)" do
    test "gateway_username/1 is p + the first 8 chars of the pod UUID" do
      assert SftpGo.gateway_username(@pod_id) == "pa1b2c3d4"
      # matches the app-<id8> namespace slice at pod.ex:239
      assert "app-#{String.slice(@pod_id, 0, 8)}" == "app-a1b2c3d4"
    end

    test "sftpfs_endpoint/1 points at the pod sidecar Service" do
      assert SftpGo.sftpfs_endpoint(@pod_id) == "sftpgo.app-a1b2c3d4.svc.cluster.local:2022"
    end

    test "build_gateway_user/3 emits provider 5 (int) and a KMS password object" do
      payload = SftpGo.build_gateway_user(@pod_id, "PodPass1!", "SideUserPass1!")

      assert payload["username"] == "pa1b2c3d4"
      assert payload["password"] == "PodPass1!"
      assert payload["home_dir"] == "/"
      assert payload["permissions"] == %{"/" => ["*"]}

      fs = payload["filesystem"]
      # runbook §2 gotcha #1: provider is an int (SFTP = 5)
      assert fs["provider"] == 5
      refute is_binary(fs["provider"])

      sftp = fs["sftpconfig"]
      assert sftp["endpoint"] == "sftpgo.app-a1b2c3d4.svc.cluster.local:2022"
      assert sftp["username"] == "sideuser"

      # runbook §2 gotcha #2: sftpfs password is a KMS object, NOT a bare string
      assert sftp["password"] == %{"status" => "Plain", "payload" => "SideUserPass1!"}
      refute is_binary(sftp["password"])
    end

    test "build_sidecar_user/1 builds the sidecar internal user (home /data)" do
      payload = SftpGo.build_sidecar_user("SideUserPass1!")
      assert payload["username"] == "sideuser"
      assert payload["password"] == "SideUserPass1!"
      assert payload["home_dir"] == "/data"
      assert payload["permissions"] == %{"/" => ["*"]}
    end

    test "kms_secret/1 wraps a plaintext secret in the KMS envelope" do
      assert SftpGo.kms_secret("hunter2") == %{"status" => "Plain", "payload" => "hunter2"}
    end
  end

  describe "new/1" do
    test "uses explicit opts and strips a trailing slash from base_url" do
      client =
        SftpGo.new(base_url: @base_url <> "/", admin_username: "admin", admin_password: "secret")

      assert client.base_url == @base_url
      assert client.admin_username == "admin"
      assert client.admin_password == "secret"
      assert client.token == nil
    end

    test "falls back to the :sftp_go app env when opts are omitted" do
      Application.put_env(:flux_vale, :sftp_go, base_url: @base_url, admin_username: "envadmin")

      client = SftpGo.new()
      assert client.base_url == @base_url
      assert client.admin_username == "envadmin"
    after
      Application.delete_env(:flux_vale, :sftp_go)
    end
  end

  describe "token/1" do
    setup do
      client = SftpGo.new(base_url: @base_url, admin_username: "admin", admin_password: "secret")
      {:ok, client: client}
    end

    test "obtains the JWT via basic auth on GET /api/v2/token", %{client: client} do
      expect(Req, :request, fn opts ->
        assert opts[:method] == :get
        assert opts[:url] == @base_url <> "/api/v2/token"
        assert opts[:auth] == {:basic, "admin", "secret"}
        assert opts[:json] == nil
        {:ok, %Req.Response{status: 200, body: %{"access_token" => "jwt-token"}}}
      end)

      assert SftpGo.token(client) == {:ok, "jwt-token"}
    end

    test "errors when the response omits access_token", %{client: client} do
      stub(Req, :request, fn _opts ->
        {:ok, %Req.Response{status: 200, body: %{"unexpected" => "shape"}}}
      end)

      assert {:error, %Error{message: "Token response missing access_token"}} =
               SftpGo.token(client)
    end

    test "errors on 401 (bad admin creds)", %{client: client} do
      stub(Req, :request, fn _opts ->
        {:ok, %Req.Response{status: 401, body: %{"message" => "invalid credentials"}}}
      end)

      assert {:error, %Error{status: 401, message: "invalid credentials"}} = SftpGo.token(client)
    end
  end

  describe "create_user/2" do
    setup do
      client =
        SftpGo.new(
          base_url: @base_url,
          admin_username: "admin",
          admin_password: "secret",
          token: "jwt-token"
        )

      {:ok, client: client}
    end

    test "POSTs the payload with bearer auth and returns the created user", %{client: client} do
      payload = SftpGo.build_gateway_user(@pod_id, "PodPass1!", "SideUserPass1!")

      expect(Req, :request, fn opts ->
        assert opts[:method] == :post
        assert opts[:url] == @base_url <> "/api/v2/users"
        assert opts[:auth] == {:bearer, "jwt-token"}
        assert opts[:json] == payload
        {:ok, %Req.Response{status: 201, body: Map.put(payload, "id", 42)}}
      end)

      assert {:ok, %{"id" => 42, "username" => "pa1b2c3d4"}} = SftpGo.create_user(client, payload)
    end

    test "propagates the runbook §2 400 when SFTPGo rejects the password shape", %{client: client} do
      stub(Req, :request, fn _opts ->
        {:ok,
         %Req.Response{
           status: 400,
           body: %{
             "message" =>
               "cannot unmarshal string into Go struct field SFTPFsConfig.filesystem.sftpconfig.password of type kms.BaseSecret"
           }
         }}
      end)

      payload = SftpGo.build_gateway_user(@pod_id, "PodPass1!", "SideUserPass1!")
      assert {:error, %Error{status: 400}} = SftpGo.create_user(client, payload)
    end

    test "errors on transport failure", %{client: client} do
      stub(Req, :request, fn _opts ->
        {:error, %Req.TransportError{reason: :connection_refused}}
      end)

      assert {:error, %Error{message: msg}} = SftpGo.create_user(client, %{})
      assert msg =~ "Connection error"
    end

    test "fetches a token first when the client has none" do
      tokenless =
        SftpGo.new(base_url: @base_url, admin_username: "admin", admin_password: "secret")

      stub(Req, :request, fn opts ->
        if String.contains?(opts[:url], "/api/v2/token") do
          {:ok, %Req.Response{status: 200, body: %{"access_token" => "fresh-jwt"}}}
        else
          assert opts[:auth] == {:bearer, "fresh-jwt"}
          {:ok, %Req.Response{status: 201, body: %{"id" => 1}}}
        end
      end)

      assert {:ok, _user} = SftpGo.create_user(tokenless, SftpGo.build_sidecar_user("pw"))
    end
  end

  describe "update_user/3" do
    test "PUTs the payload to /api/v2/users/:id" do
      client = SftpGo.new(base_url: @base_url, token: "jwt-token")

      expect(Req, :request, fn opts ->
        assert opts[:method] == :put
        assert opts[:url] == @base_url <> "/api/v2/users/42"
        assert opts[:auth] == {:bearer, "jwt-token"}
        assert opts[:json] == %{"password" => "RotatedPass1!"}
        {:ok, %Req.Response{status: 200, body: %{"id" => 42}}}
      end)

      assert {:ok, _user} = SftpGo.update_user(client, 42, %{"password" => "RotatedPass1!"})
    end
  end

  describe "delete_user/2" do
    test "DELETEs /api/v2/users/:id and returns :ok" do
      client = SftpGo.new(base_url: @base_url, token: "jwt-token")

      expect(Req, :request, fn opts ->
        assert opts[:method] == :delete
        assert opts[:url] == @base_url <> "/api/v2/users/42"
        assert opts[:auth] == {:bearer, "jwt-token"}
        assert opts[:json] == nil
        {:ok, %Req.Response{status: 204, body: ""}}
      end)

      assert SftpGo.delete_user(client, 42) == :ok
    end

    test "errors when the user does not exist" do
      client = SftpGo.new(base_url: @base_url, token: "jwt-token")

      stub(Req, :request, fn _opts ->
        {:ok, %Req.Response{status: 404, body: %{"message" => "user not found"}}}
      end)

      assert {:error, %Error{status: 404}} = SftpGo.delete_user(client, 999)
    end
  end

  describe "Error.from_response/1" do
    test "extracts the message from a body with an \"error\" key" do
      error =
        Error.from_response({:ok, %Req.Response{status: 422, body: %{"error" => "validation failed"}}})

      assert %Error{status: 422, message: "validation failed"} = error
    end

    test "falls back to a generic message when the body has no recognizable key" do
      error = Error.from_response({:ok, %Req.Response{status: 500, body: %{"trace" => "..."}}})
      assert %Error{status: 500, message: msg} = error
      assert msg =~ "SFTPGo API error (HTTP 500)"
    end

    test "wraps a transport error as a connection error" do
      error = Error.from_response({:error, %Req.TransportError{reason: :econnrefused}})
      assert %Error{status: nil, message: msg} = error
      assert msg =~ "Connection error"
    end

    test "wraps any other error reason" do
      error = Error.from_response({:error, :timeout})
      assert %Error{status: nil, message: msg} = error
      assert msg =~ "SFTPGo request failed"
    end
  end
end
