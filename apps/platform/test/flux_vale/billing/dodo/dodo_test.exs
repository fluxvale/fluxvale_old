defmodule FluxVale.Billing.DodoTest do
  @moduledoc """
  Unit tests for the Dodo Payments Req client.

  Mocks Req.post/2 and Req.get/2 via Mimic (the project's mandated mocking
  library). Tests assert the client builds the correct request shape (URL,
  auth, body, metadata) and translates HTTP/network failures into the
  documented error atoms.

  Does NOT hit the real Dodo API. End-to-end testing is a manual sandbox
  exercise (see docs/beads/fluxvale-bzf/fluxvale-bzf.3.md).
  """

  use FluxVale.DataCase, async: true
  use Mimic

  alias FluxVale.Billing.Dodo
  alias FluxVale.Identity.User

  setup do
    user = build_user(%{email: "dodo-test-#{System.unique_integer([:positive])}@example.com"})

    # Default config so the client can build URLs. Tests that exercise the
    # missing_config branch temporarily clear these.
    prev_packages = Application.get_env(:flux_vale, :dodo_credit_packages)
    prev_base_url = Application.get_env(:flux_vale, :dodo_api_base_url)
    prev_return_url = Application.get_env(:flux_vale, :dodo_return_url)

    Application.put_env(:flux_vale, :dodo_credit_packages, %{
      500 => "prod_5",
      1000 => "prod_10",
      2500 => "prod_25",
      5000 => "prod_50"
    })

    Application.put_env(:flux_vale, :dodo_api_base_url, "https://test.dodopayments.com")
    Application.put_env(:flux_vale, :dodo_return_url, "https://fluxvale.test/billing")

    on_exit(fn ->
      (is_nil(prev_packages) && Application.delete_env(:flux_vale, :dodo_credit_packages)) ||
        Application.put_env(:flux_vale, :dodo_credit_packages, prev_packages)

      (is_nil(prev_base_url) && Application.delete_env(:flux_vale, :dodo_api_base_url)) ||
        Application.put_env(:flux_vale, :dodo_api_base_url, prev_base_url)

      (is_nil(prev_return_url) && Application.delete_env(:flux_vale, :dodo_return_url)) ||
        Application.put_env(:flux_vale, :dodo_return_url, prev_return_url)
    end)

    # Mimic the FluxVale.Secrets.get/1 call so the client sees a fake API key.
    stub(FluxVale.Secrets, :get, fn
      "DODO_API_KEY" -> "test_api_key_xyz"
      _other -> nil
    end)

    {:ok, user: user}
  end

  describe "create_checkout/2" do
    test "builds correct request and returns checkout_url on success", %{user: user} do
      expect(Req, :post, fn _client, opts ->
        assert opts[:url] == "https://test.dodopayments.com/checkouts"

        assert %{
                 product_cart: [%{product_id: "prod_10", quantity: 1}],
                 customer: %{email: email},
                 return_url: "https://fluxvale.test/billing",
                 metadata: %{
                   "fluxvale_user_id" => user_id,
                   "fluxvale_credits" => 1000
                 }
               } = opts[:json]

        assert email == to_string(user.email)
        assert user_id == user.id

        {:ok,
         %Req.Response{
           status: 200,
           body: %{"checkout_url" => "https://test.dodopayments.com/checkout/sess_abc"}
         }}
      end)

      assert {:ok, %{checkout_url: url}} = Dodo.create_checkout(user, 1000)
      assert url == "https://test.dodopayments.com/checkout/sess_abc"
    end

    test "returns :unknown_package when credits is not in the map", %{user: user} do
      assert {:error, :unknown_package} == Dodo.create_checkout(user, 700)
    end

    test "returns :api_error on non-2xx response", %{user: user} do
      expect(Req, :post, fn _client, _opts ->
        {:ok, %Req.Response{status: 400, body: %{"error" => "bad product"}}}
      end)

      assert {:error, :api_error} == Dodo.create_checkout(user, 500)
    end

    test "returns :api_error when 2xx response is missing checkout_url", %{user: user} do
      expect(Req, :post, fn _client, _opts ->
        {:ok, %Req.Response{status: 200, body: %{"unexpected" => "shape"}}}
      end)

      assert {:error, :api_error} == Dodo.create_checkout(user, 500)
    end

    test "returns :network_error when Req fails before a response", %{user: user} do
      expect(Req, :post, fn _client, _opts ->
        {:error, %Req.TransportError{reason: :econnrefused}}
      end)

      assert {:error, :network_error} == Dodo.create_checkout(user, 500)
    end

    test "returns :missing_config when API key is not set", %{user: user} do
      stub(FluxVale.Secrets, :get, fn _name -> nil end)

      assert {:error, :missing_config} == Dodo.create_checkout(user, 500)
    end

    test "returns :missing_config when base URL is not set", %{user: user} do
      prev = Application.get_env(:flux_vale, :dodo_api_base_url)
      Application.delete_env(:flux_vale, :dodo_api_base_url)

      on_exit(fn ->
        Application.put_env(:flux_vale, :dodo_api_base_url, prev)
      end)

      assert {:error, :missing_config} == Dodo.create_checkout(user, 500)
    end

    test "returns :missing_config when return URL is not set", %{user: user} do
      prev = Application.get_env(:flux_vale, :dodo_return_url)
      Application.delete_env(:flux_vale, :dodo_return_url)

      on_exit(fn ->
        Application.put_env(:flux_vale, :dodo_return_url, prev)
      end)

      assert {:error, :missing_config} == Dodo.create_checkout(user, 500)
    end
  end

  describe "get_payment/1" do
    test "returns the parsed payment on success" do
      expect(Req, :get, fn _client, opts ->
        assert opts[:url] == "https://test.dodopayments.com/payments/pay_abc"

        {:ok, %Req.Response{status: 200, body: %{"payment_id" => "pay_abc", "amount" => 500}}}
      end)

      assert {:ok, %{"payment_id" => "pay_abc", "amount" => 500}} =
               Dodo.get_payment("pay_abc")
    end

    test "returns :api_error on 404" do
      expect(Req, :get, fn _client, _opts ->
        {:ok, %Req.Response{status: 404, body: %{"error" => "not found"}}}
      end)

      assert {:error, :api_error} == Dodo.get_payment("pay_missing")
    end

    test "returns :network_error when get_payment fails to connect" do
      expect(Req, :get, fn _client, _opts ->
        {:error, %Req.TransportError{reason: :econnrefused}}
      end)

      assert {:error, :network_error} == Dodo.get_payment("pay_net_err")
    end
  end
end
