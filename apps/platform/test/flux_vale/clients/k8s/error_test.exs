defmodule FluxVale.Clients.K8s.ErrorTest do
  use ExUnit.Case, async: true

  alias FluxVale.Clients.K8s.Error

  describe "from_response/1" do
    test "returns not_found error for 404" do
      body = %{"message" => "Namespace not found"}
      error = Error.from_response({:ok, %{status: 404, body: body}})

      assert error.status_code == 404
      assert error.reason == :not_found
      assert error.message == "Namespace not found"
      assert error.details == body
    end

    test "returns already_exists error for 409" do
      body = %{"message" => "Resource already exists"}
      error = Error.from_response({:ok, %{status: 409, body: body}})

      assert error.status_code == 409
      assert error.reason == :already_exists
      assert error.message == "Resource already exists"
    end

    test "returns forbidden error for 403" do
      body = %{"message" => "Access denied"}
      error = Error.from_response({:ok, %{status: 403, body: body}})

      assert error.status_code == 403
      assert error.reason == :forbidden
      assert error.message == "Access denied"
    end

    test "returns api_error for other 4xx/5xx status codes" do
      body = %{"message" => "Internal server error"}
      error = Error.from_response({:ok, %{status: 500, body: body}})

      assert error.status_code == 500
      assert error.reason == :api_error
      assert error.message == "Internal server error"
    end

    test "returns default message when no message in body" do
      error = Error.from_response({:ok, %{status: 404, body: %{}}})

      assert error.reason == :not_found
      assert error.message == "Resource not found"
    end

    test "returns connection_error for Mint.TransportError" do
      transport_error = %Mint.TransportError{reason: :econnrefused}
      error = Error.from_response({:error, transport_error})

      assert error.status_code == nil
      assert error.reason == :connection_error
      assert error.message =~ "Connection error"
      assert error.message =~ "econnrefused"
    end

    test "returns connection_error for generic error tuple" do
      error = Error.from_response({:error, %{reason: :timeout}})

      assert error.status_code == nil
      assert error.reason == :connection_error
      assert error.message =~ "Connection error"
    end

    test "returns api_error for unknown error format" do
      error = Error.from_response(:unexpected_error)

      assert error.status_code == nil
      assert error.reason == :api_error
      assert error.message =~ "Unknown error"
    end

    test "extracts status as message when message field not present" do
      body = %{"status" => "Failure"}
      error = Error.from_response({:ok, %{status: 400, body: body}})

      assert error.message == "Failure"
    end
  end

  describe "invalid_spec/1" do
    test "creates invalid_spec error" do
      error = Error.invalid_spec("Missing required field: image")

      assert error.status_code == nil
      assert error.reason == :invalid_spec
      assert error.message == "Missing required field: image"
      assert error.details == nil
    end
  end

  describe "timeout/1" do
    test "creates timeout error" do
      error = Error.timeout("Timeout waiting for deployment to be ready")

      assert error.status_code == nil
      assert error.reason == :timeout
      assert error.message == "Timeout waiting for deployment to be ready"
      assert error.details == nil
    end
  end
end
