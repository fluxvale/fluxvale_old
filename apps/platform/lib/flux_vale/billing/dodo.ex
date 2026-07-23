defmodule FluxVale.Billing.Dodo do
  @moduledoc """
  Req-based client for the Dodo Payments API.

  Wraps the two operations FluxVale needs from Dodo:
    * `create_checkout/2` — start a hosted Checkout Session for a credit package
    * `get_payment/1` — fetch a payment by id (reconciliation / debugging)

  All requests use Bearer auth via `DODO_API_KEY` and target the configured
  base URL (`DODO_API_BASE_URL`, defaults to the test mode endpoint). Req is
  the project's mandated HTTP client — never use HTTPoison/Tesla/httpc.

  ## Error model

  Both functions return `{:ok, result}` or `{:error, reason}` where `reason` is
  a descriptive atom. Callers should not inspect the raw Req response — the
  client translates HTTP/network failures into the atoms listed per-function.
  """

  alias FluxVale.Identity.User

  require Logger

  @type checkout_result :: {:ok, %{checkout_url: String.t()}} | {:error, atom()}
  @type payment_result :: {:ok, map()} | {:error, atom()}

  @doc """
  Creates a Dodo Checkout Session for the given user and credit package.

  ## Parameters

    * `user` — the FluxVale user buying credits (must have a personal org with
      a wallet; the caller is responsible for ensuring this)
    * `credits` — integer credit amount (e.g. `500` for $5.00). Must match a
      configured package in `:dodo_credit_packages`.

  ## Metadata

  Two metadata fields are attached to the checkout so the webhook can identify
  who to credit and how much without an email round-trip:

      %{
        "fluxvale_user_id" => user.id,
        "fluxvale_credits" => credits
      }

  Dodo echoes `metadata` back in the `payment.succeeded` webhook payload under
  `data.metadata`, which the webhook controller reads to post credits.

  ## Returns

    * `{:ok, %{checkout_url: url}}` — redirect the user to `url`
    * `{:error, :unknown_package}` — `credits` is not in the configured map
    * `{:error, :missing_config}` — API key, base URL, or return URL not configured
    * `{:error, :api_error}` — Dodo returned non-2xx; see logs for body
    * `{:error, :network_error}` — Req failed before getting a response
  """
  @spec create_checkout(User.t(), pos_integer()) :: checkout_result()
  def create_checkout(%User{} = user, credits) when is_integer(credits) and credits > 0 do
    with {:ok, product_id} <- product_id_for_credits(credits),
         {:ok, api_key} <- fetch_api_key(),
         {:ok, base_url} <- fetch_base_url(),
         {:ok, return_url} <- fetch_return_url() do
      body = %{
        product_cart: [%{product_id: product_id, quantity: 1}],
        customer: %{email: to_string(user.email)},
        return_url: return_url,
        metadata: %{
          "fluxvale_user_id" => user.id,
          "fluxvale_credits" => credits
        }
      }

      url = "#{String.trim_trailing(base_url, "/")}/checkouts"

      api_key
      |> req_client()
      |> Req.post(url: url, json: body)
      |> handle_checkout_response()
    end
  end

  @doc """
  Retrieves a payment from Dodo by id. Used for manual reconciliation when
  debugging webhook issues; not in the happy path.

  ## Returns

    * `{:ok, payment_map}` — parsed payment resource
    * `{:error, :missing_config}` — API key or base URL not configured
    * `{:error, :api_error}` — Dodo returned non-2xx
    * `{:error, :network_error}` — Req failed before getting a response
  """
  @spec get_payment(String.t()) :: payment_result()
  def get_payment(payment_id) when is_binary(payment_id) do
    with {:ok, api_key} <- fetch_api_key(),
         {:ok, base_url} <- fetch_base_url() do
      url = "#{String.trim_trailing(base_url, "/")}/payments/#{payment_id}"

      api_key
      |> req_client()
      |> Req.get(url: url)
      |> handle_payment_response()
    end
  end

  # ----------------------------------------------------------------------------
  # Internals
  # ----------------------------------------------------------------------------

  defp product_id_for_credits(credits) do
    packages = Application.get_env(:flux_vale, :dodo_credit_packages, %{})

    case Map.fetch(packages, credits) do
      {:ok, product_id} when is_binary(product_id) -> {:ok, product_id}
      :error -> {:error, :unknown_package}
    end
  end

  defp fetch_api_key do
    case FluxVale.Secrets.get("DODO_API_KEY") do
      nil -> {:error, :missing_config}
      key when is_binary(key) -> {:ok, key}
    end
  end

  defp fetch_base_url do
    case Application.get_env(:flux_vale, :dodo_api_base_url) do
      nil -> {:error, :missing_config}
      # coveralls-ignore-next-line - defensive: empty-string config guard
      "" -> {:error, :missing_config}
      url when is_binary(url) -> {:ok, url}
    end
  end

  defp fetch_return_url do
    case Application.get_env(:flux_vale, :dodo_return_url) do
      nil -> {:error, :missing_config}
      # coveralls-ignore-next-line - defensive: empty-string config guard
      "" -> {:error, :missing_config}
      url when is_binary(url) -> {:ok, url}
    end
  end

  # Default Req client with bearer auth header. Tests stub Req.post/2 and
  # Req.get/2 directly via Mimic (Mimic owns Req in this repo).
  defp req_client(api_key) do
    Req.new(auth: {:bearer, api_key})
  end

  defp handle_checkout_response(result) do
    case result do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        case body do
          %{"checkout_url" => url} when is_binary(url) ->
            {:ok, %{checkout_url: url}}

          _malformed_body ->
            Logger.error("Dodo checkout response missing checkout_url: #{inspect(body)}")
            {:error, :api_error}
        end

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.warning("Dodo checkout API returned #{status}: #{inspect(body)}")
        {:error, :api_error}

      {:error, exception} ->
        Logger.warning("Dodo checkout API network error: #{inspect(exception)}")
        {:error, :network_error}
    end
  end

  defp handle_payment_response(result) do
    case result do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.warning("Dodo payment API returned #{status}: #{inspect(body)}")
        {:error, :api_error}

      {:error, exception} ->
        Logger.warning("Dodo payment API network error: #{inspect(exception)}")
        {:error, :network_error}
    end
  end
end
