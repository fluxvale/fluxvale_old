defmodule FluxValeWeb.Plugs.SessionTest do
  use ExUnit.Case, async: true

  alias FluxValeWeb.Plugs.Session

  describe "session_options/0" do
    test "includes domain when session_domain is set" do
      Application.put_env(:flux_vale, :session_domain, "fluxvale.com")

      opts = Session.session_options()
      assert opts[:domain] == "fluxvale.com"
      assert opts[:store] == :cookie
      assert opts[:key] == "_flux_vale_key"

      Application.delete_env(:flux_vale, :session_domain)
    end

    test "omits domain when session_domain is nil" do
      Application.delete_env(:flux_vale, :session_domain)

      opts = Session.session_options()
      refute Keyword.has_key?(opts, :domain)
      assert opts[:store] == :cookie
    end
  end
end
