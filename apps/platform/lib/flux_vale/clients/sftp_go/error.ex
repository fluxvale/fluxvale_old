defmodule FluxVale.Clients.SftpGo.Error do
  @moduledoc """
  Structured error for SFTPGo gateway REST API failures.

  Mirrors `FluxVale.Clients.K8s.Error`. All SFTPGo client functions return
  `{:ok, result} | {:error, %__MODULE__{}}`.
  """

  @derive {Inspect, except: [:body]}
  defstruct [:status, :message, :body]

  @type t :: %__MODULE__{
          status: pos_integer() | nil,
          message: String.t(),
          body: term() | nil
        }

  @doc """
  Builds an error from a `Req` response tuple.
  """
  @spec from_response(term()) :: t()
  def from_response({:ok, %Req.Response{status: status, body: body}}) when status >= 400 do
    %__MODULE__{
      status: status,
      message: extract_message(body) || "SFTPGo API error (HTTP #{status})",
      body: body
    }
  end

  def from_response({:error, %Req.TransportError{} = error}) do
    %__MODULE__{status: nil, message: "Connection error: #{Exception.message(error)}", body: nil}
  end

  def from_response({:error, reason}) do
    %__MODULE__{status: nil, message: "SFTPGo request failed: #{inspect(reason)}", body: nil}
  end

  defp extract_message(%{"message" => message}) when is_binary(message), do: message
  defp extract_message(%{"error" => message}) when is_binary(message), do: message
  defp extract_message(_other), do: nil
end
