defmodule FluxVale.Billing.Dodo.Webhook do
  @moduledoc ~S"""
  Standard Webhooks signature verification and payload parsing for Dodo Payments.

  Dodo sends webhooks following the [Standard Webhooks spec](https://github.com/standard-webhooks/standard-webhooks).
  Each request carries three headers — `webhook-id`, `webhook-timestamp`,
  `webhook-signature` — that must be verified against the raw request body
  using the `DODO_WEBHOOK_KEY` secret (base64-encoded) before any business
  logic runs.

  ## Verification algorithm

      signed_message = "#{webhook_id}.#{webhook_timestamp}.#{raw_payload}"
      expected_sig   = "v1," <> Base.encode64(hmac_sha256(decoded_secret, signed_message))

  The `webhook-signature` header is a space-separated list of `v1,{sig}` entries
  (one per active signing key — supports rotation). Verification succeeds if
  any entry constant-time-compares equal to `expected_sig`.

  ## Replay protection

  Reject any webhook whose `webhook-timestamp` is older than 5 minutes to
  prevent replay attacks. Dodo retries with exponential backoff for ~28 hours,
  so legitimate retries always arrive within the window.
  """

  @max_age_seconds 5 * 60

  @doc """
  Verifies a Dodo webhook's signature.

  ## Parameters

    * `raw_payload` — the exact bytes of the request body (NOT re-encoded JSON)
    * `headers` — a map with string keys `"webhook-id"`, `"webhook-timestamp"`,
      `"webhook-signature"`
    * `secret` — the base64-encoded `DODO_WEBHOOK_KEY` from the Dodo dashboard

  ## Returns

    * `:ok` — signature is valid and fresh
    * `{:error, reason}` — missing header, stale timestamp, signature mismatch,
      or malformed payload

  `reason` is a descriptive atom; callers typically map this to a 401 response
  without leaking the specific reason to the caller.
  """
  @spec verify(binary(), map(), binary()) :: :ok | {:error, atom() | {atom(), String.t()}}
  def verify(raw_payload, headers, secret) when is_binary(raw_payload) and is_binary(secret) do
    with {:ok, webhook_id} <- fetch_header(headers, "webhook-id"),
         {:ok, webhook_timestamp} <- fetch_header(headers, "webhook-timestamp"),
         {:ok, webhook_signature} <- fetch_header(headers, "webhook-signature"),
         :ok <- validate_freshness(webhook_timestamp),
         {:ok, decoded_secret} <- decode_secret(secret) do
      if signature_matches?(
           raw_payload,
           webhook_id,
           webhook_timestamp,
           decoded_secret,
           webhook_signature
         ) do
        :ok
      else
        {:error, :signature_mismatch}
      end
    end
  end

  @doc """
  Parses a verified webhook payload into a map.

  Returns `{:ok, map}` on success or `{:error, :invalid_json}`.
  """
  @spec parse_payload(binary()) :: {:ok, map()} | {:error, :invalid_json}
  def parse_payload(raw_payload) when is_binary(raw_payload) do
    case Phoenix.json_library().decode(raw_payload) do
      {:ok, parsed} when is_map(parsed) -> {:ok, parsed}
      {:ok, _non_object} -> {:error, :invalid_json}
      {:error, _decode_error} -> {:error, :invalid_json}
    end
  end

  # ----------------------------------------------------------------------------
  # Internals
  # ----------------------------------------------------------------------------

  defp fetch_header(headers, name) do
    case Map.fetch(headers, name) do
      {:ok, value} when is_binary(value) and value != "" -> {:ok, value}
      _missing -> {:error, {:missing_header, name}}
    end
  end

  defp validate_freshness(webhook_timestamp) do
    case Integer.parse(webhook_timestamp) do
      {ts, ""} when is_integer(ts) ->
        now = System.system_time(:second)

        if abs(now - ts) <= @max_age_seconds do
          :ok
        else
          {:error, :stale_timestamp}
        end

      _unparseable ->
        {:error, :invalid_timestamp}
    end
  end

  defp decode_secret(secret) do
    case Base.decode64(secret) do
      {:ok, decoded} -> {:ok, decoded}
      :error -> {:error, :invalid_secret}
    end
  end

  defp signature_matches?(raw_payload, webhook_id, webhook_timestamp, decoded_secret, webhook_signature) do
    signed_message = "#{webhook_id}.#{webhook_timestamp}.#{raw_payload}"
    expected_mac = :crypto.mac(:hmac, :sha256, decoded_secret, signed_message)
    expected_signature = "v1," <> Base.encode64(expected_mac)

    # The header may contain multiple space-separated signatures (key rotation).
    # Verification passes if any matches in constant time.
    webhook_signature
    |> String.split(" ")
    |> Enum.any?(&Plug.Crypto.secure_compare(&1, expected_signature))
  end
end
