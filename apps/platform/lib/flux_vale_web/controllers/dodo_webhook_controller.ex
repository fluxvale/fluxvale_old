defmodule FluxValeWeb.DodoWebhookController do
  @moduledoc """
  Receives Dodo Payments webhooks.

  Route: `POST /api/webhooks/dodo` (unauthenticated scope — Dodo calls this
  from outside; auth is via the Standard Webhooks HMAC signature, not the
  FluxVale session).

  ## Flow

  1. Read raw body from `conn.assigns.raw_body` (captured by
     `FluxValeWeb.Plugs.RawBody` so signature verification sees the exact bytes
     Dodo sent, not re-encoded JSON).
  2. Verify the `webhook-{id,timestamp,signature}` headers against the body
     using the `DODO_WEBHOOK_KEY` secret. Reject with 401 if invalid.
  3. Parse the JSON payload and dispatch on `type`:
     - `"payment.succeeded"` — extract `fluxvale_user_id` and `fluxvale_credits`
       from `data.metadata`, post credits to the user's wallet via
       `Billing.post/5` with `idempotency_key: payment_id`. Always returns 200
       (Dodo retries on non-2xx).
     - Any other type — log and return 200 (Dodo expects 2xx acknowledgement).
  4. Always return 200 for valid-signature requests, even on duplicate or
     unknown events. Dodo's retry window is ~28 hours; returning non-2xx for
     unknown events would trigger pointless retries.

  ## Idempotency

  `payment_id` is used as the `idempotency_key` when posting credits. The
  existing `(wallet_id, idempotency_key)` unique constraint in the ledger
  handles replayed webhooks automatically — same payment → same transaction,
  no double-credit.

  ## Multi-brand defensive check

  Reads `data.brand_id` and warns (via Logger) if it doesn't match the
  configured FluxVale brand ID, but still processes the webhook. When Product2
  ships, a Dodo Transformation will route webhooks by brand_id before they hit
  FluxVale's endpoint; this check catches misconfigurations early.

  See: `docs/beads/fluxvale-bzf/fluxvale-bzf.3.md` and
  `lib/flux_vale/billing/dodo/webhook.ex`.
  """

  use FluxValeWeb, :controller

  alias FluxVale.Accounts
  alias FluxVale.Billing
  alias FluxVale.Billing.Dodo.Webhook

  require Logger

  @doc """
  Handles an incoming Dodo webhook.
  """
  def webhook(conn, _params) do
    with {:ok, raw_body} <- read_raw_body(conn),
         {:ok, secret} <- fetch_webhook_secret(),
         :ok <- Webhook.verify(raw_body, webhook_headers(conn), secret),
         {:ok, payload} <- Webhook.parse_payload(raw_body) do
      case process_event(payload) do
        :ok ->
          json(conn, %{received: true})

        {:error, :retryable} ->
          # Transient failure (DB error during credit post). Return 500 so Dodo
          # retries with exponential backoff — without this the user pays but
          # gets no credits, and we never get a second chance.
          conn
          |> put_status(:internal_server_error)
          |> json(%{error: "internal_error"})

        {:error, _non_retryable} ->
          # Malformed event, unknown user, missing metadata, or unhandled
          # event type — retrying won't change the outcome. Acknowledge so
          # Dodo stops retrying.
          json(conn, %{received: true})
      end
    else
      {:error, {:missing_header, name}} ->
        Logger.warning("Dodo webhook rejected: missing header #{inspect(name)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "invalid_signature"})

      {:error, reason}
      when reason in [:stale_timestamp, :invalid_timestamp, :signature_mismatch, :invalid_secret] ->
        Logger.warning("Dodo webhook rejected: #{inspect(reason)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "invalid_signature"})

      {:error, :missing_secret} ->
        Logger.error("Dodo webhook rejected: DODO_WEBHOOK_KEY not configured")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "misconfigured"})

      {:error, :no_raw_body} ->
        Logger.error("Dodo webhook rejected: no raw body in conn (RawBody plug misconfigured)")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "misconfigured"})

      {:error, :invalid_json} ->
        Logger.warning("Dodo webhook rejected: invalid JSON payload")
        # Return 200 so Dodo doesn't retry malformed payloads forever.
        json(conn, %{received: true})

      {:error, reason} ->
        # coveralls-ignore-start - Defensive: any other error is unexpected and
        # would require a novel failure mode in the verify/parse pipeline.
        Logger.error("Dodo webhook unexpected error: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "internal_error"})

        # coveralls-ignore-stop
    end
  end

  # ----------------------------------------------------------------------------
  # Event processing
  # ----------------------------------------------------------------------------

  defp process_event(%{"type" => "payment.succeeded", "data" => data}) do
    check_brand_id(data)
    handle_payment_succeeded(data)
  end

  defp process_event(%{"type" => type}) do
    # Acknowledge all other event types (payment.failed, subscription.*, etc.)
    # so Dodo doesn't retry. FluxVale only acts on payment.succeeded for now.
    Logger.info("Dodo webhook received unhandled event type: #{type}")
    :ok
  end

  defp process_event(payload) do
    Logger.warning("Dodo webhook payload missing type field: #{inspect(payload)}")
    :ok
  end

  defp handle_payment_succeeded(%{"payment_id" => payment_id, "metadata" => metadata})
       when is_binary(payment_id) and is_map(metadata) do
    with {:ok, user_id} <- fetch_metadata(metadata, "fluxvale_user_id"),
         {:ok, credits} <- fetch_metadata(metadata, "fluxvale_credits"),
         {:ok, wallet} <- wallet_for_user(user_id) do
      case Billing.post(wallet, :credit, credits, :purchase, idempotency_key: "dodo:#{payment_id}") do
        {:ok, _txn} ->
          Logger.info("Dodo webhook credited #{credits} to user #{user_id} (payment #{payment_id})")

          :ok

        {:error, reason} ->
          # Real failure (DB error, constraint violation other than idempotency).
          # Mark as retryable so the controller returns 500 — Dodo will retry.
          # (The idempotent replay path returns {:ok, txn}, not {:error, _},
          # so this only fires on genuine failures.)
          Logger.error("Dodo webhook credit post failed: #{inspect(reason)}")
          {:error, :retryable}
      end
    end
  end

  defp handle_payment_succeeded(_malformed_data) do
    # Missing payment_id or metadata — retrying won't help.
    {:error, :non_retryable}
  end

  defp check_brand_id(%{"brand_id" => brand_id}) do
    expected = Application.get_env(:flux_vale, :dodo_brand_id)

    if expected && brand_id != expected do
      Logger.warning(
        "Dodo webhook brand_id mismatch: got #{inspect(brand_id)}, expected #{inspect(expected)} (processing anyway)"
      )
    end
  end

  defp check_brand_id(_data), do: :ok

  # ----------------------------------------------------------------------------
  # Conn helpers
  # ----------------------------------------------------------------------------

  defp read_raw_body(conn) do
    case conn.assigns[:raw_body] do
      body when is_binary(body) and byte_size(body) > 0 -> {:ok, body}
      _empty -> {:error, :no_raw_body}
    end
  end

  defp webhook_headers(conn) do
    %{
      "webhook-id" => header_first(conn, "webhook-id"),
      "webhook-timestamp" => header_first(conn, "webhook-timestamp"),
      "webhook-signature" => header_first(conn, "webhook-signature")
    }
  end

  defp header_first(conn, name) do
    conn
    |> get_req_header(name)
    |> List.first()
  end

  defp fetch_webhook_secret do
    case FluxVale.Secrets.get("DODO_WEBHOOK_KEY") do
      nil -> {:error, :missing_secret}
      key when is_binary(key) -> {:ok, key}
    end
  end

  defp fetch_metadata(metadata, key) do
    case Map.fetch(metadata, key) do
      {:ok, value} when not is_nil(value) -> {:ok, value}
      :error -> {:error, {:missing_metadata, key}}
    end
  end

  defp wallet_for_user(user_id) do
    # Look up the user's personal org, then ensure/load its wallet.
    case Accounts.personal_org_for_user(user_id) do
      {:ok, org} ->
        Billing.ensure_wallet(org)

      :none ->
        Logger.error("Dodo webhook could not find personal org for user #{user_id}")
        {:error, :user_not_found}
    end
  end
end
