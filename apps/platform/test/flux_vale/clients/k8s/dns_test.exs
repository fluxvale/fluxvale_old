defmodule FluxVale.Clients.K8s.DnsTest do
  use ExUnit.Case, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Dns

  # Dns is copied so resolve/1, resolve_a/1, and resolve_cname/1 — all called via
  # qualified __MODULE__ references — can be stubbed. We never proxy the Erlang
  # :inet_res module (Mimic cannot cleanly copy it).
  setup_all do
    Mimic.copy(Dns)
    :ok
  end

  describe "resolves_to?/2" do
    test "true when an A record matches the expected IP" do
      stub(Dns, :resolve, fn "myapp.example.com" ->
        {:ok, ["203.0.113.10"]}
      end)

      assert Dns.resolves_to?("myapp.example.com", "203.0.113.10")
    end

    test "true when a CNAME target matches the expected host" do
      stub(Dns, :resolve, fn "myapp.example.com" ->
        {:ok, ["traefik.fluxvale.app"]}
      end)

      assert Dns.resolves_to?("myapp.example.com", "traefik.fluxvale.app")
    end

    test "matching is case-insensitive and trims whitespace" do
      stub(Dns, :resolve, fn "myapp.example.com" ->
        {:ok, ["  Traefik.FluxVale.App  "]}
      end)

      assert Dns.resolves_to?("myapp.example.com", "traefik.fluxvale.app")
    end

    test "false when no target matches" do
      stub(Dns, :resolve, fn "myapp.example.com" ->
        {:ok, ["198.51.100.5"]}
      end)

      refute Dns.resolves_to?("myapp.example.com", "203.0.113.10")
    end

    test "false when resolution fails" do
      stub(Dns, :resolve, fn "myapp.example.com" -> {:error, :no_records} end)

      refute Dns.resolves_to?("myapp.example.com", "203.0.113.10")
    end
  end

  describe "resolve/1" do
    test "combines A-record IPs and CNAME targets" do
      stub(Dns, :resolve_a, fn _host -> ["203.0.113.10"] end)
      stub(Dns, :resolve_cname, fn _host -> ["traefik.fluxvale.app"] end)

      assert {:ok, targets} = Dns.resolve("myapp.example.com")
      assert "203.0.113.10" in targets
      assert "traefik.fluxvale.app" in targets
    end

    test "returns :no_records when nothing resolves" do
      stub(Dns, :resolve_a, fn _host -> [] end)
      stub(Dns, :resolve_cname, fn _host -> [] end)

      assert {:error, :no_records} = Dns.resolve("nonexistent.example")
    end

    test "returns only A records when no CNAME present" do
      stub(Dns, :resolve_a, fn _host -> ["203.0.113.10", "203.0.113.11"] end)
      stub(Dns, :resolve_cname, fn _host -> [] end)

      assert {:ok, targets} = Dns.resolve("myapp.example.com")
      assert Enum.sort(targets) == ["203.0.113.10", "203.0.113.11"]
    end
  end
end
