defmodule FluxVale.Billing.Dodo.WebhookTest do
  @moduledoc """
  Unit tests for Standard Webhooks signature verification.

  Tests cover: valid signature acceptance, signature mismatch, replay
  protection (stale timestamp), missing/invalid headers, secret decoding
  edge cases, and payload parsing. Uses real HMAC computation against the
  same algorithm Standard Webhooks specifies, so a passing test confirms
  FluxVale's verifier will accept real Dodo webhooks.
  """

  use ExUnit.Case, async: true

  alias FluxVale.Billing.Dodo.Webhook

  # Test secret — base64-encoded 32 random bytes. Mimics what Dodo's dashboard
  # would issue. Real value doesn't matter as long as both sides agree.
  @secret_bytes :crypto.strong_rand_bytes(32)
  @secret_base64 Base.encode64(@secret_bytes)

  describe "verify/3" do
    test "accepts a valid signature" do
      payload = ~s({"type":"payment.succeeded","data":{"payment_id":"pay_123"}})
      webhook_id = "msg_abc123"
      # Use a fresh timestamp (now).
      timestamp = now_timestamp()

      signature = sign(webhook_id, timestamp, payload)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert :ok == Webhook.verify(payload, headers, @secret_base64)
    end

    test "accepts when the signature header contains multiple space-separated sigs" do
      payload = ~s({"type":"payment.succeeded"})
      webhook_id = "msg_multi"
      timestamp = now_timestamp()

      real_sig = sign(webhook_id, timestamp, payload)
      # Add a decoy sig in front — verification should still succeed because
      # the real sig appears in the list.
      signature_header = "v1,invalid_base64_pretend_sig== #{real_sig}"

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature_header
      }

      assert :ok == Webhook.verify(payload, headers, @secret_base64)
    end

    test "rejects a tampered payload (signature mismatch)" do
      payload = ~s({"type":"payment.succeeded","data":{"payment_id":"pay_123"}})
      tampered_payload = ~s({"type":"payment.succeeded","data":{"payment_id":"pay_999"}})

      webhook_id = "msg_tampered"
      timestamp = now_timestamp()

      signature = sign(webhook_id, timestamp, payload)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert {:error, :signature_mismatch} ==
               Webhook.verify(tampered_payload, headers, @secret_base64)
    end

    test "rejects a signature from a different secret" do
      payload = ~s({"type":"payment.succeeded"})
      webhook_id = "msg_wrong_secret"
      timestamp = now_timestamp()

      wrong_secret_bytes = :crypto.strong_rand_bytes(32)

      signature = sign(webhook_id, timestamp, payload, wrong_secret_bytes)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert {:error, :signature_mismatch} ==
               Webhook.verify(payload, headers, @secret_base64)
    end

    test "rejects a stale timestamp (replay protection)" do
      payload = ~s({"type":"payment.succeeded"})
      webhook_id = "msg_stale"
      # 1 hour ago — well outside the 5-minute window.
      timestamp = Integer.to_string(System.system_time(:second) - 3600)

      signature = sign(webhook_id, timestamp, payload)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert {:error, :stale_timestamp} ==
               Webhook.verify(payload, headers, @secret_base64)
    end

    test "rejects a future timestamp (clock skew protection)" do
      payload = ~s({"type":"payment.succeeded"})
      webhook_id = "msg_future"
      # 1 hour in the future.
      timestamp = Integer.to_string(System.system_time(:second) + 3600)

      signature = sign(webhook_id, timestamp, payload)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert {:error, :stale_timestamp} ==
               Webhook.verify(payload, headers, @secret_base64)
    end

    test "rejects a non-numeric timestamp" do
      payload = ~s({"type":"payment.succeeded"})
      webhook_id = "msg_bad_ts"

      signature = sign(webhook_id, "not_a_number", payload)

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => "not_a_number",
        "webhook-signature" => signature
      }

      assert {:error, :invalid_timestamp} ==
               Webhook.verify(payload, headers, @secret_base64)
    end

    test "rejects when a header is missing" do
      payload = ~s({"type":"payment.succeeded"})
      timestamp = now_timestamp()

      headers_missing_sig = %{
        "webhook-id" => "msg_x",
        "webhook-timestamp" => timestamp
      }

      assert {:error, {:missing_header, "webhook-signature"}} ==
               Webhook.verify(payload, headers_missing_sig, @secret_base64)
    end

    test "rejects when a header is empty" do
      payload = ~s({"type":"payment.succeeded"})
      timestamp = now_timestamp()

      headers_empty = %{
        "webhook-id" => "",
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,whatever"
      }

      assert {:error, {:missing_header, "webhook-id"}} ==
               Webhook.verify(payload, headers_empty, @secret_base64)
    end

    test "rejects an invalid base64 secret" do
      # Base64.decode64("not!!!valid!!!") returns :error
      payload = ~s({"type":"payment.succeeded"})
      timestamp = now_timestamp()

      headers = %{
        "webhook-id" => "msg_x",
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,abc"
      }

      assert {:error, :invalid_secret} ==
               Webhook.verify(payload, headers, "not!!!valid!!!")
    end
  end

  describe "parse_payload/1" do
    test "parses a valid JSON object" do
      raw = ~s({"type":"payment.succeeded","data":{"payment_id":"pay_123"}})

      assert {:ok, %{"type" => "payment.succeeded", "data" => %{"payment_id" => "pay_123"}}} ==
               Webhook.parse_payload(raw)
    end

    test "returns error on invalid JSON" do
      assert {:error, :invalid_json} == Webhook.parse_payload("not json at all")
    end

    test "returns error on a JSON array (not an object)" do
      assert {:error, :invalid_json} == Webhook.parse_payload("[1,2,3]")
    end
  end

  # Helpers ----------------------------------------------------------------

  defp now_timestamp do
    :second
    |> System.system_time()
    |> Integer.to_string()
  end

  # Mirrors the verification algorithm. If both sides agree, the verifier
  # accepts; if either diverges, the verifier rejects. This makes the test
  # self-checking against the spec.
  defp sign(webhook_id, timestamp, payload, secret_bytes \\ @secret_bytes) do
    signed_message = "#{webhook_id}.#{timestamp}.#{payload}"
    mac = :crypto.mac(:hmac, :sha256, secret_bytes, signed_message)
    "v1," <> Base.encode64(mac)
  end
end
