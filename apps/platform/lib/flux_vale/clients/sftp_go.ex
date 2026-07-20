defmodule FluxVale.Clients.SftpGo do
  @moduledoc """
  REST client for the shared SFTPGo gateway (`fluxvale-vfz.7`).

  Provisions per-pod SFTP access on the gateway: a gateway user `p<id8>` whose
  `sftpfs` backend proxies to the pod's sidecar
  (`sftpgo.app-<id8>.svc:2022`). This is the connection layer;
  `fluxvale-vfz.4` wires it into the pod lifecycle and exposes the credential
  API.

  ## Identity → SFTP-user mapping

  A pod with `sftp_enabled` (see `pod.ex:513`) maps to:

    * a gateway SFTP user `p<id8>` — the credentials the pod owner enters in
      FileZilla/rclone (PikaPods parity).
    * a sidecar internal user `sideuser` — the account the gateway's `sftpfs`
      connects as to reach the pod's `/data` PVC.

  `<id8>` is the first 8 chars of the pod UUID — the same slice used for the
  `app-<id8>` namespace (`pod.ex:239`).

  ## Configuration

  Wired by `fluxvale-vfz.4` via app env:

      config :flux_vale, :sftp_go,
        base_url: "http://sftpgo-gateway.platform.svc:8080",
        admin_username: "admin",
        admin_password: {:system, "SFTPGO_ADMIN_PASSWORD"}

  Tests pass explicit opts to `new/1` and stub `Req.request/1` via Mimic.
  """

  alias FluxVale.Clients.SftpGo.Error

  # SFTPGo filesystem provider enum (`sftpgo/sdk` `kms/filesystem.go`).
  # SFTP = 5 (runbook §2: this is an int, not a string).
  @sftp_provider 5

  @sidecar_port 2022
  @cluster_suffix "svc.cluster.local"
  @receive_timeout 15_000

  defstruct [:base_url, :admin_username, :admin_password, :token]

  @type t :: %__MODULE__{
          base_url: String.t() | nil,
          admin_username: String.t() | nil,
          admin_password: String.t() | nil,
          token: String.t() | nil
        }

  ## Construction

  @doc """
  Builds a client from `opts`, falling back to the `:sftp_go` app env.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    config = Application.get_env(:flux_vale, :sftp_go, [])

    %__MODULE__{
      base_url: String.trim_trailing(Keyword.get(opts, :base_url, config[:base_url]) || "", "/"),
      admin_username: Keyword.get(opts, :admin_username, config[:admin_username]),
      admin_password: Keyword.get(opts, :admin_password, config[:admin_password]),
      token: Keyword.get(opts, :token)
    }
  end

  ## Identity → SFTP-user mapping (pure, no network)

  @doc """
  Derives the gateway SFTP username for a pod: `p` + the first 8 chars of the
  pod's UUID (mirrors the `app-<id8>` namespace at `pod.ex:239`).
  """
  @spec gateway_username(String.t()) :: String.t()
  def gateway_username(pod_id) do
    "p" <> pod_id8(pod_id)
  end

  @doc """
  The `sftpfs` endpoint the gateway connects through — the pod's sidecar
  Service (`sftpgo`, created at `pod.ex:864`).
  """
  @spec sftpfs_endpoint(String.t()) :: String.t()
  def sftpfs_endpoint(pod_id) do
    "sftpgo.app-#{pod_id8(pod_id)}.#{@cluster_suffix}:#{@sidecar_port}"
  end

  @doc """
  Builds the gateway user payload: a `p<id8>` SFTP user whose `sftpfs` backend
  proxies to the pod's sidecar as `sideuser`.

  Honors the SFTPGo REST gotchas (runbook §2): `filesystem.provider` is the
  integer `5`, and the `sftpfs` password is a KMS object — not a bare string.
  """
  @spec build_gateway_user(
          pod_id :: String.t(),
          password :: String.t(),
          sidecar_password :: String.t()
        ) ::
          map()
  def build_gateway_user(pod_id, password, sidecar_password) do
    %{
      "status" => 1,
      "username" => gateway_username(pod_id),
      "password" => password,
      "home_dir" => "/",
      "permissions" => %{"/" => ["*"]},
      "filesystem" => %{
        "provider" => @sftp_provider,
        "sftpconfig" => %{
          "endpoint" => sftpfs_endpoint(pod_id),
          "username" => "sideuser",
          "password" => kms_secret(sidecar_password)
        }
      }
    }
  end

  @doc """
  Builds the sidecar's internal `sideuser` payload — the account the gateway's
  `sftpfs` connects as. Home `/data` is the PVC mount (`deployment.ex:458`).
  """
  @spec build_sidecar_user(password :: String.t()) :: map()
  def build_sidecar_user(password) do
    %{
      "status" => 1,
      "username" => "sideuser",
      "password" => password,
      "home_dir" => "/data",
      "permissions" => %{"/" => ["*"]}
    }
  end

  @doc """
  Wraps a plaintext secret in SFTPGo's KMS envelope (`{"status":"Plain",...}`).

  SFTPGo encrypts it at rest on save. Passing a bare string for the `sftpfs`
  password fails with the runbook §2 400.
  """
  @spec kms_secret(String.t()) :: map()
  def kms_secret(payload) do
    %{"status" => "Plain", "payload" => payload}
  end

  ## Auth

  @doc """
  Obtains a gateway admin JWT via basic auth (`GET /api/v2/token`).
  """
  @spec token(t()) :: {:ok, String.t()} | {:error, Error.t()}
  def token(%__MODULE__{} = client) do
    case request(
           client,
           :get,
           "/api/v2/token",
           {:basic, client.admin_username, client.admin_password},
           nil
         ) do
      {:ok, %{"access_token" => tok} = _body} when is_binary(tok) ->
        {:ok, tok}

      {:ok, body} ->
        {:error, %Error{status: nil, message: "Token response missing access_token", body: body}}

      {:error, %Error{} = error} ->
        {:error, error}
    end
  end

  ## User lifecycle

  @doc """
  Creates a gateway user. `payload` is typically `build_gateway_user/3` output.
  Returns `{:ok, user_map}` (SFTPGo's response includes the numeric `id`).
  """
  @spec create_user(t(), map()) :: {:ok, map()} | {:error, Error.t()}
  def create_user(%__MODULE__{} = client, payload) when is_map(payload) do
    with {:ok, token} <- ensure_token(client) do
      request(client, :post, "/api/v2/users", {:bearer, token}, payload)
    end
  end

  @doc """
  Updates a gateway user by numeric id (e.g. password rotation).
  """
  @spec update_user(t(), pos_integer(), map()) :: {:ok, map()} | {:error, Error.t()}
  def update_user(%__MODULE__{} = client, id, payload) when is_integer(id) and id > 0 and is_map(payload) do
    with {:ok, token} <- ensure_token(client) do
      request(client, :put, "/api/v2/users/#{id}", {:bearer, token}, payload)
    end
  end

  @doc """
  Deletes a gateway user by numeric id.
  """
  @spec delete_user(t(), pos_integer()) :: :ok | {:error, Error.t()}
  def delete_user(%__MODULE__{} = client, id) when is_integer(id) and id > 0 do
    with {:ok, token} <- ensure_token(client) do
      case request(client, :delete, "/api/v2/users/#{id}", {:bearer, token}, nil) do
        {:ok, _body} -> :ok
        {:error, %Error{} = error} -> {:error, error}
      end
    end
  end

  ## Internal

  defp ensure_token(%__MODULE__{token: tok}) when is_binary(tok), do: {:ok, tok}
  defp ensure_token(client), do: token(client)

  defp request(%__MODULE__{} = client, method, path, auth, body) do
    opts =
      maybe_put_json(
        [
          method: method,
          url: client.base_url <> path,
          auth: auth,
          receive_timeout: @receive_timeout
        ],
        body
      )

    case Req.request(opts) do
      {:ok, %Req.Response{status: status} = resp} when status < 400 ->
        {:ok, resp.body}

      {:ok, %Req.Response{} = resp} ->
        {:error, Error.from_response({:ok, resp})}

      {:error, _reason} = error ->
        {:error, Error.from_response(error)}
    end
  end

  defp maybe_put_json(opts, nil), do: opts
  defp maybe_put_json(opts, body), do: Keyword.put(opts, :json, body)

  defp pod_id8(pod_id) do
    pod_id
    |> to_string()
    |> String.slice(0, 8)
  end
end
