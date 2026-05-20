defmodule FluxVale.SecretsTest do
  @moduledoc """
  Tests for FluxVale.Secrets module.

  Covers all environment paths including the production fnox integration,
  which is exercised using mock executables.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias FluxVale.Secrets

  setup do
    on_exit(fn ->
      Application.delete_env(:flux_vale, :secrets_env_override)
      Application.delete_env(:flux_vale, :fnox_executable)
      Application.delete_env(:flux_vale, :secrets_cache)
    end)
  end

  describe "get/1 in dev/test environments" do
    test "returns environment variable when present" do
      System.put_env("TEST_SECRET_FLUXVALE", "test-value-123")

      assert Secrets.get("TEST_SECRET_FLUXVALE") == "test-value-123"
    after
      System.delete_env("TEST_SECRET_FLUXVALE")
    end

    test "returns nil for missing secrets" do
      assert Secrets.get("NONEXISTENT_SECRET_12345") == nil
    end
  end

  describe "get/1 in production mode" do
    setup do
      Application.put_env(:flux_vale, :secrets_env_override, :prod)
      :ok
    end

    test "retrieves secret from fnox when available" do
      mock_fnox =
        create_mock_fnox("""
        #!/bin/bash
        if [ "$1" = "get" ] && [ "$2" = "PROD_SECRET" ]; then
          echo "fnox-secret-value"
          exit 0
        fi
        echo "not found" >&2
        exit 1
        """)

      Application.put_env(:flux_vale, :fnox_executable, mock_fnox)

      assert Secrets.get("PROD_SECRET") == "fnox-secret-value"

      File.rm!(mock_fnox)
    end

    test "falls back to env var when fnox fails and logs warning" do
      System.put_env("FALLBACK_SECRET", "fallback-value")

      Application.put_env(:flux_vale, :fnox_executable, "/nonexistent/fnox-binary")

      assert capture_log(fn ->
               assert Secrets.get("FALLBACK_SECRET") == "fallback-value"
             end) =~ "fnox executable not found"
    after
      System.delete_env("FALLBACK_SECRET")
    end

    test "falls back to nil when fnox fails and no env var is set" do
      Application.put_env(:flux_vale, :fnox_executable, "/nonexistent/fnox-binary")

      assert capture_log(fn ->
               assert Secrets.get("MISSING_EVERYWHERE") == nil
             end) =~ "fnox executable not found"
    end

    test "falls back to env var when fnox exits with error" do
      System.put_env("FNOX_ERROR_FALLBACK", "error-fallback-value")

      error_fnox =
        create_mock_fnox("""
        #!/bin/bash
        echo "fnox command failed" >&2
        exit 1
        """)

      Application.put_env(:flux_vale, :fnox_executable, error_fnox)

      logs =
        capture_log(fn ->
          assert Secrets.get("FNOX_ERROR_FALLBACK") == "error-fallback-value"
        end)

      assert logs =~ "fnox get FNOX_ERROR_FALLBACK failed"
      assert logs =~ "Falling back to environment variable"

      File.rm!(error_fnox)
    after
      System.delete_env("FNOX_ERROR_FALLBACK")
    end

    test "caches fnox results and avoids re-invoking the CLI" do
      # First, create a working mock fnox
      working_fnox =
        create_mock_fnox("""
        #!/bin/bash
        echo "cached-value"
        exit 0
        """)

      Application.put_env(:flux_vale, :fnox_executable, working_fnox)
      Application.delete_env(:flux_vale, :secrets_cache)

      # First call should invoke fnox
      assert Secrets.get("CACHE_TEST") == "cached-value"

      # Replace with a failing fnox — if caching works, we still get the old value
      failing_fnox =
        create_mock_fnox("""
        #!/bin/bash
        echo "should-not-be-called" >&2
        exit 1
        """)

      Application.put_env(:flux_vale, :fnox_executable, failing_fnox)

      # Second call should return cached value without invoking the failing fnox
      assert Secrets.get("CACHE_TEST") == "cached-value"

      File.rm!(working_fnox)
      File.rm!(failing_fnox)
    end
  end

  describe "get!/1" do
    test "returns environment variable when present" do
      System.put_env("TEST_SECRET_FLUXVALE_2", "test-value-456")

      assert Secrets.get!("TEST_SECRET_FLUXVALE_2") == "test-value-456"
    after
      System.delete_env("TEST_SECRET_FLUXVALE_2")
    end

    test "raises when secret is missing" do
      assert_raise RuntimeError, ~r/TEST_SECRET_FLUXVALE_MISSING/, fn ->
        Secrets.get!("TEST_SECRET_FLUXVALE_MISSING")
      end
    end

    test "raises in production mode when fnox fails and no env var is set" do
      Application.put_env(:flux_vale, :secrets_env_override, :prod)
      Application.put_env(:flux_vale, :fnox_executable, "/nonexistent/fnox-binary")

      assert_raise RuntimeError, ~r/MISSING_PROD_SECRET/, fn ->
        Secrets.get!("MISSING_PROD_SECRET")
      end
    end
  end

  # Helper to create a temporary executable mock script
  defp create_mock_fnox(script_content) do
    tmp_dir = System.tmp_dir!()
    path = Path.join(tmp_dir, "mock_fnox_#{System.unique_integer([:positive])}")
    File.write!(path, script_content)
    File.chmod!(path, 0o755)
    path
  end
end
