defmodule FluxValeWeb.BillingControllerTest do
  @moduledoc """
  Controller tests for the buy-credits endpoint.

  Exercises authenticated access, valid/invalid credit amounts, and the
  upstream error mapping (Dodo api_error → 502). Mocks the Dodo client at the
  module boundary so the test doesn't hit the real Dodo API.
  """

  use FluxValeWeb.ConnCase, async: true
  use Mimic

  alias FluxVale.Billing.Dodo

  setup do
    user = build_user(%{email: "buy-#{System.unique_integer([:positive])}@example.com"})

    # Default packages so the controller can look up product IDs. Tests that
    # exercise the unknown_package path pass invalid amounts directly.
    prev_packages = Application.get_env(:flux_vale, :dodo_credit_packages)

    Application.put_env(:flux_vale, :dodo_credit_packages, %{
      500 => "prod_5",
      1000 => "prod_10",
      2500 => "prod_25",
      5000 => "prod_50"
    })

    on_exit(fn ->
      (is_nil(prev_packages) && Application.delete_env(:flux_vale, :dodo_credit_packages)) ||
        Application.put_env(:flux_vale, :dodo_credit_packages, prev_packages)
    end)

    conn =
      build_conn()
      |> Phoenix.ConnTest.init_test_session(%{})
      |> Plug.Conn.put_session(:user_id, user.id)

    {:ok, user: user, conn: conn}
  end

  describe "POST /api/billing/buy-credits" do
    test "returns the checkout_url on success", %{conn: conn} do
      expect(Dodo, :create_checkout, fn _user, 1000 ->
        {:ok, %{checkout_url: "https://test.dodopayments.com/checkout/sess_xyz"}}
      end)

      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 1000})

      assert %{"checkout_url" => "https://test.dodopayments.com/checkout/sess_xyz"} =
               json_response(result, 200)
    end

    test "accepts integer credits in the request body", %{conn: conn} do
      expect(Dodo, :create_checkout, fn _user, 500 -> {:ok, %{checkout_url: "https://x"}} end)
      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 500})
      assert %{"checkout_url" => _url} = json_response(result, 200)
    end

    test "returns 400 for unknown credit package", %{conn: conn} do
      # No Dodo expectation — controller should reject before calling the client.
      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 700})

      assert %{"error" => "invalid_credits"} = json_response(result, 400)
    end

    test "returns 400 for non-positive credits", %{conn: conn} do
      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 0})
      assert %{"error" => "invalid_credits"} = json_response(result, 400)
    end

    test "returns 400 when credits is missing", %{conn: conn} do
      result = post(conn, ~p"/api/billing/buy-credits", %{})
      assert %{"error" => "invalid_credits"} = json_response(result, 400)
    end

    test "returns 502 when Dodo reports api_error", %{conn: conn} do
      expect(Dodo, :create_checkout, fn _user, 500 -> {:error, :api_error} end)
      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 500})
      assert %{"error" => "checkout_failed"} = json_response(result, 502)
    end

    test "returns 502 when Dodo reports network_error", %{conn: conn} do
      expect(Dodo, :create_checkout, fn _user, 500 -> {:error, :network_error} end)
      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 500})
      assert %{"error" => "checkout_failed"} = json_response(result, 502)
    end

    test "returns 401 when not authenticated (no current_user in assigns)" do
      conn = Phoenix.ConnTest.init_test_session(build_conn(), %{})

      result = post(conn, ~p"/api/billing/buy-credits", %{credits: 500})
      assert %{"error" => "unauthorized"} = json_response(result, 401)
    end
  end
end
