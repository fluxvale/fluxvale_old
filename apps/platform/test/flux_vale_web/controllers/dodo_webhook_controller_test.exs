defmodule FluxValeWeb.DodoWebhookControllerTest do
  @moduledoc """
  Controller tests for the Dodo Payments webhook endpoint.

  Exercises the full happy path (valid signature → wallet credited), replay
  protection (duplicate payment_id → no double-credit), signature rejection,
  unknown event handling, and metadata-missing edge cases.

  Uses real HMAC signing against the Standard Webhooks spec so a passing test
  confirms FluxVale's verifier will accept real Dodo webhooks.
  """

  use FluxValeWeb.ConnCase, async: true
  use Mimic

  alias FluxVale.Accounts
  alias FluxVale.Billing
  alias FluxVale.Identity.User

  @secret_bytes :crypto.strong_rand_bytes(32)
  @secret_base64 Base.encode64(@secret_bytes)

  setup do
    user = build_user(%{email: "dodo-wh-#{System.unique_integer([:positive])}@example.com"})
    {:ok, org, _created?} = Accounts.provision_personal_org(user)
    {:ok, wallet} = Billing.ensure_wallet(org)

    # Seed a balance so deductions in negative-test paths are possible
    {:ok, _txn} = Billing.post(wallet, :credit, 10_000, :welcome)

    # Stub FluxVale.Secrets so the controller sees our test webhook secret
    stub(FluxVale.Secrets, :get, fn
      "DODO_WEBHOOK_KEY" -> @secret_base64
      _other -> nil
    end)

    {:ok, user: user, org: org, wallet: wallet}
  end

  describe "POST /api/webhooks/dodo" do
    test "credits the wallet on valid payment.succeeded webhook", %{user: user, wallet: wallet} do
      balance_before = Billing.balance(wallet)

      payload =
        payment_succeeded_payload(user.id, 1500, "pay_#{System.unique_integer([:positive])}")

      conn =
        build_webhook_conn(build_conn(), payload)

      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}

      # Verify the credit landed. Billing.balance/1 reloads via Ash.load!, so
      # the wallet struct's stale fields don't matter.
      assert Billing.balance(wallet) == balance_before + 1500
    end

    test "does NOT double-credit on replayed webhook (idempotency)", %{user: user, wallet: wallet} do
      balance_before = Billing.balance(wallet)

      payment_id = "pay_replay_#{System.unique_integer([:positive])}"
      payload = payment_succeeded_payload(user.id, 800, payment_id)

      # First delivery — credits
      conn1 = build_webhook_conn(build_conn(), payload)
      first = post(conn1, ~p"/api/webhooks/dodo", payload)
      assert json_response(first, 200) == %{"received" => true}

      # Second delivery — same payment_id, must NOT credit again
      conn2 = build_webhook_conn(build_conn(), payload)
      second = post(conn2, ~p"/api/webhooks/dodo", payload)
      assert json_response(second, 200) == %{"received" => true}

      # Total credited should be exactly once, not twice.
      assert Billing.balance(wallet) == balance_before + 800
    end

    test "rejects with 401 when signature is invalid", %{user: user} do
      payload = payment_succeeded_payload(user.id, 500, "pay_abc")

      conn =
        build_conn()
        |> assign(:raw_body, encode_payload(payload))
        |> put_req_header("webhook-id", "msg_x")
        |> put_req_header("webhook-timestamp", now_timestamp())
        |> put_req_header("webhook-signature", "v1,totally_invalid_signature==")

      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 401) == %{"error" => "invalid_signature"}
    end

    test "returns 200 and does not credit on unhandled event type", %{user: user, wallet: wallet} do
      balance_before = Billing.balance(wallet)

      payload =
        generic_webhook_payload(%{
          "type" => "payment.failed",
          "data" => %{"payment_id" => "pay_fail", "metadata" => %{}}
        })

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      assert Billing.balance(wallet) == balance_before
    end

    test "returns 200 and does not credit when payment.succeeded metadata is missing", %{
      user: user,
      wallet: wallet
    } do
      balance_before = Billing.balance(wallet)

      payload =
        generic_webhook_payload(%{
          "type" => "payment.succeeded",
          "data" => %{"payment_id" => "pay_no_meta", "metadata" => nil}
        })

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      assert Billing.balance(wallet) == balance_before
    end

    test "returns 200 and does not credit when metadata map is empty", %{
      user: user,
      wallet: wallet
    } do
      balance_before = Billing.balance(wallet)

      payload =
        generic_webhook_payload(%{
          "type" => "payment.succeeded",
          "data" => %{"payment_id" => "pay_empty_meta", "metadata" => %{}}
        })

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      assert Billing.balance(wallet) == balance_before
    end

    test "returns 200 and does not credit when user_id metadata doesn't match any user", %{
      wallet: wallet
    } do
      balance_before = Billing.balance(wallet)

      payload =
        payment_succeeded_payload(
          "00000000-0000-0000-0000-000000000000",
          500,
          "pay_ghost"
        )

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      assert Billing.balance(wallet) == balance_before
    end

    test "returns 500 when Billing.post fails so Dodo retries", %{user: user, wallet: wallet} do
      balance_before = Billing.balance(wallet)

      # Force the credit post to fail. Idempotent replays of real payments
      # return {:ok, txn}, so this only fires on genuine DB-level failures.
      expect(Billing, :post, fn _wallet, :credit, _credits, :purchase, _opts ->
        {:error, :forced_failure}
      end)

      payload =
        payment_succeeded_payload(
          user.id,
          500,
          "pay_force_fail_#{System.unique_integer([:positive])}"
        )

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 500) == %{"error" => "internal_error"}
      # Wallet balance must not have changed — no credit was posted.
      assert Billing.balance(wallet) == balance_before
    end

    test "returns 500 when DODO_WEBHOOK_KEY is not configured", %{user: user} do
      stub(FluxVale.Secrets, :get, fn _name -> nil end)

      payload = payment_succeeded_payload(user.id, 500, "pay_no_secret")
      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 500) == %{"error" => "misconfigured"}
    end

    test "returns 200 on invalid JSON payload (no retry for malformed)", %{user: user} do
      raw_body = "this is not json at all"
      webhook_id = "msg_#{:rand.uniform(1_000_000)}"
      timestamp = now_timestamp()
      signature = sign(webhook_id, timestamp, raw_body)

      conn =
        build_conn()
        |> assign(:raw_body, raw_body)
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", signature)

      # Controller reads from conn.assigns.raw_body (set above), not from the
      # request body — post/3's params just need to be something ConnTest accepts.
      result = post(conn, ~p"/api/webhooks/dodo", %{})

      assert json_response(result, 200) == %{"received" => true}
    end

    test "returns 200 when payload is missing the type field", %{user: user, wallet: wallet} do
      balance_before = Billing.balance(wallet)

      payload = %{"business_id" => "biz_test", "data" => %{}}
      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      assert Billing.balance(wallet) == balance_before
    end

    test "credits and warns when brand_id doesn't match configured value", %{
      user: user,
      wallet: wallet
    } do
      prev_brand = Application.get_env(:flux_vale, :dodo_brand_id)
      Application.put_env(:flux_vale, :dodo_brand_id, "brand_expected")

      on_exit(fn ->
        Application.put_env(:flux_vale, :dodo_brand_id, prev_brand)
      end)

      balance_before = Billing.balance(wallet)

      payload =
        user.id
        |> payment_succeeded_payload(
          500,
          "pay_brand_mismatch_#{System.unique_integer([:positive])}"
        )
        |> put_in(["data", "brand_id"], "brand_wrong")

      conn = build_webhook_conn(build_conn(), payload)
      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 200) == %{"received" => true}
      # Should still credit despite the brand mismatch warning.
      assert Billing.balance(wallet) == balance_before + 500
    end

    test "returns 401 when webhook headers are missing entirely", %{user: user} do
      payload = payment_succeeded_payload(user.id, 500, "pay_no_headers")

      conn = assign(build_conn(), :raw_body, encode_payload(payload))

      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 401) == %{"error" => "invalid_signature"}
    end

    test "returns 500 when raw_body is not in conn assigns", %{user: user} do
      payload = payment_succeeded_payload(user.id, 500, "pay_no_raw")
      raw_body = encode_payload(payload)
      webhook_id = "msg_#{:rand.uniform(1_000_000)}"
      timestamp = now_timestamp()
      signature = sign(webhook_id, timestamp, raw_body)

      # Intentionally DON'T assign :raw_body — simulates RawBody plug misconfigured.
      conn =
        build_conn()
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", signature)

      result = post(conn, ~p"/api/webhooks/dodo", payload)

      assert json_response(result, 500) == %{"error" => "misconfigured"}
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # Phoenix.ConnTest bypasses Plug.Parsers, so conn.assigns.raw_body is never
  # populated by the RawBody plug during tests. We set it manually using the
  # same JSON-encoded bytes we sign over, so the verifier accepts our signature.
  defp build_webhook_conn(conn, payload) do
    raw_body = encode_payload(payload)
    webhook_id = "msg_#{:rand.uniform(1_000_000)}"
    timestamp = now_timestamp()
    signature = sign(webhook_id, timestamp, raw_body)

    conn
    |> assign(:raw_body, raw_body)
    |> put_req_header("webhook-id", webhook_id)
    |> put_req_header("webhook-timestamp", timestamp)
    |> put_req_header("webhook-signature", signature)
  end

  defp sign(webhook_id, timestamp, raw_body) do
    signed_message = "#{webhook_id}.#{timestamp}.#{raw_body}"
    mac = :crypto.mac(:hmac, :sha256, @secret_bytes, signed_message)
    "v1," <> Base.encode64(mac)
  end

  defp payment_succeeded_payload(user_id, credits, payment_id) do
    %{
      "business_id" => "biz_test",
      "type" => "payment.succeeded",
      "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
      "data" => %{
        "payload_type" => "Payment",
        "payment_id" => payment_id,
        "metadata" => %{
          "fluxvale_user_id" => user_id,
          "fluxvale_credits" => credits
        }
      }
    }
  end

  defp generic_webhook_payload(map), do: map

  defp encode_payload(payload) do
    payload
    |> Jason.encode_to_iodata!()
    |> IO.iodata_to_binary()
  end

  defp now_timestamp do
    :second
    |> System.system_time()
    |> Integer.to_string()
  end
end
