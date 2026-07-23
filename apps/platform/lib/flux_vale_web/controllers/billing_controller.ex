defmodule FluxValeWeb.BillingController do
  @moduledoc """
  Controller for FluxVale billing endpoints exposed to the authenticated frontend.

  Handles:
  - `POST /api/billing/buy-credits` — initiate a Dodo Payments checkout for a
    configured credit package. Returns the hosted checkout URL for the frontend
    to redirect to.
  """

  use FluxValeWeb, :controller

  alias FluxVale.Billing.Dodo

  @doc """
  Creates a Dodo Checkout Session for the authenticated user.

  ## Request body

      %{"credits" => 500}

  `credits` must be a positive integer matching one of the configured packages
  in `:dodo_credit_packages` (e.g. 500 for the $5 package). Other amounts
  return 400.

  ## Responses

      # Success
      200 %{"checkout_url" => "https://test.dodopayments.com/checkout/..."}

      # Invalid credits amount or unknown package
      400 %{"error" => "invalid_credits"}

      # Upstream Dodo failure (api_error / network_error / missing_config)
      502 %{"error" => "checkout_failed"}

      # Missing current_user (shouldn't happen — :api pipeline requires auth)
      401 %{"error" => "unauthorized"}
  """
  def buy_credits(conn, params) do
    case conn.assigns[:current_user] do
      nil ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "unauthorized"})

      user ->
        with {:ok, credits} <- parse_credits(params),
             {:ok, %{checkout_url: url}} <- Dodo.create_checkout(user, credits) do
          json(conn, %{checkout_url: url})
        else
          {:error, :invalid_credits} ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: "invalid_credits"})

          {:error, :unknown_package} ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: "invalid_credits"})

          {:error, _reason} ->
            # Don't leak Dodo-specific errors to the client; log them inside Dodo.
            conn
            |> put_status(:bad_gateway)
            |> json(%{error: "checkout_failed"})
        end
    end
  end

  defp parse_credits(%{"credits" => credits}) when is_integer(credits) and credits > 0 do
    {:ok, credits}
  end

  defp parse_credits(%{"credits" => credits}) when is_binary(credits) do
    case Integer.parse(credits) do
      {n, ""} when n > 0 -> {:ok, n}
      _non_integer -> {:error, :invalid_credits}
    end
  end

  defp parse_credits(_unparseable), do: {:error, :invalid_credits}
end
