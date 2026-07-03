defmodule FluxVale.Clients.K8s.Dns do
  @moduledoc """
  DNS resolution for custom-domain CNAME/A validation.

  Before requesting a TLS certificate for a user's custom domain, we verify the
  domain actually points at the cluster's ingress address. This prevents issuing
  certificates for domains we do not control or that are not routed to us.

  Resolution uses Erlang's `:inet_res`. The public `resolve/1` is the single
  seam through which `resolves_to?/2` consults DNS, so it is the only function
  that needs stubbing in unit tests.

  Unlike the K8s resource modules, failures here are returned as
  `{:error, :no_records}` atoms rather than `%Error{}` structs, since DNS
  resolution is not a Kubernetes API call.
  """

  @type target :: String.t()

  @doc """
  Resolves a domain to the list of targets that point at it: resolved A-record
  IPs and any CNAME canonical name.

  Returns `{:ok, [target]}` (possibly empty) or `{:error, :no_records}` when
  neither A nor CNAME records could be resolved.
  """
  @spec resolve(String.t()) :: {:ok, [target]} | {:error, :no_records}
  def resolve(domain) do
    host = String.to_charlist(domain)

    targets = __MODULE__.resolve_a(host) ++ __MODULE__.resolve_cname(host)

    if targets == [] do
      {:error, :no_records}
    else
      {:ok, targets}
    end
  end

  @doc """
  Returns true if `domain` resolves to `expected`.

  `expected` is the cluster's ingress IP or canonical host (e.g. the wildcard
  CNAME target that points at the cluster, such as `traefik.fluxvale.app`, or a
  cluster ingress IP). Matching is case-insensitive and exact.

  Returns `false` on any resolution failure — verification should not pass when
  we cannot confirm the domain points at us.
  """
  @spec resolves_to?(String.t(), String.t()) :: boolean()
  def resolves_to?(domain, expected) do
    case __MODULE__.resolve(domain) do
      {:ok, targets} -> matches?(targets, expected)
      {:error, _reason} -> false
    end
  end

  defp matches?(targets, expected) do
    norm_expected = normalize(expected)

    Enum.any?(targets, fn target -> normalize(target) == norm_expected end)
  end

  defp normalize(value) when is_binary(value) do
    value
    |> String.trim()
    |> String.downcase()
  end

  # coveralls-ignore-next-line - defensive: targets are always binary strings from resolve/1
  defp normalize(_value), do: nil

  # A-record resolution. :hostent tuple shape: {:hostent, name, aliases, type, len, addr_list}
  #
  # Public (@doc false) so it can be stubbed in tests via Mimic without proxying
  # the Erlang `:inet_res` module directly (Mimic cannot cleanly copy :inet_res).
  # The bodies below are coveralls-ignored: they hit the real resolver and are
  # exercised only in live/integration tests, like the kubeconfig File.read shim.
  @doc false
  @spec resolve_a(charlist()) :: [target()]
  # coveralls-ignore-start
  def resolve_a(host) do
    case :inet.gethostbyname(host, :inet) do
      {:ok, {:hostent, _name, _aliases, _type, _len, addr_list}} ->
        Enum.map(addr_list, fn addr ->
          addr
          |> :inet.ntoa()
          |> to_string()
        end)

      _error ->
        []
    end
  end

  # CNAME resolution. Public (@doc false) for the same testability reason as above.
  @doc false
  @spec resolve_cname(charlist()) :: [target()]
  def resolve_cname(host) do
    case :inet_res.lookup(host, :in, :cname) do
      [] -> []
      records -> Enum.map(records, &to_string/1)
    end
  end

  # coveralls-ignore-stop
end
