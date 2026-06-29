defmodule FluxVale.Seeds.CatalogDataTest do
  @moduledoc """
  Unit tests for `FluxVale.Seeds.CatalogData` YAML normalization.

  These do not touch the database — they verify the string-keyed YAML is
  converted to the atom-keyed maps the rest of the codebase expects, that
  `configurable_env_vars` parses every supported type, and that malformed
  schema data fails loudly at load time.
  """
  use ExUnit.Case, async: true

  alias FluxVale.Seeds.CatalogData

  @fixture Path.join([
             __DIR__,
             "../../support/fixtures/catalog_data_with_env_vars.yaml"
           ])

  describe "entries/1 — configurable_env_vars" do
    test "defaults to an empty map when omitted" do
      # The real catalog_data.yaml omits configurable_env_vars for Kavita.
      [entry] = CatalogData.entries(default_catalog_path())
      version = hd(hd(entry.apps).versions)
      assert version.configurable_env_vars == %{}
    end

    test "keeps field keys and type values as strings (matches jsonb round-trip)" do
      [entry] = CatalogData.entries(@fixture)
      version = hd(hd(entry.apps).versions)
      schema = version.configurable_env_vars

      # Env-var name keys stay as strings (arbitrary identifiers).
      assert Map.keys(schema) == ["ENABLE_TLS", "SMTP_HOST", "SMTP_PASSWORD", "SMTP_PORT"]

      host = schema["SMTP_HOST"]
      assert host["label"] == "SMTP Host"
      assert host["description"] == "SMTP server hostname"
      assert host["type"] == "string"
      assert host["required"] == false
      assert host["default"] == ""
      assert host["secret"] == false
    end

    test "parses all three supported types" do
      [entry] = CatalogData.entries(@fixture)
      schema = hd(hd(entry.apps).versions).configurable_env_vars

      assert schema["SMTP_HOST"]["type"] == "string"
      assert schema["SMTP_PORT"]["type"] == "integer"
      assert schema["SMTP_PORT"]["default"] == 587
      assert schema["ENABLE_TLS"]["type"] == "boolean"
      assert schema["ENABLE_TLS"]["default"] == true
    end

    test "preserves the secret flag" do
      [entry] = CatalogData.entries(@fixture)
      schema = hd(hd(entry.apps).versions).configurable_env_vars

      refute schema["SMTP_HOST"]["secret"]
      assert schema["SMTP_PASSWORD"]["secret"]
    end

    test "raises on an unknown field name" do
      assert_raise RuntimeError, ~r/unknown configurable_env_vars field "labl"/, fn ->
        unknown_field_yaml()
        |> tmp_path()
        |> CatalogData.entries()
      end
    end

    test "raises on an unsupported type" do
      assert_raise RuntimeError, ~r/unknown configurable_env_vars type "text"/, fn ->
        unknown_type_yaml()
        |> tmp_path()
        |> CatalogData.entries()
      end
    end

    test "raises descriptively when configurable_env_vars is not a mapping" do
      assert_raise RuntimeError, ~r/must be a mapping of env-var names to spec maps/, fn ->
        non_mapping_yaml()
        |> tmp_path()
        |> CatalogData.entries()
      end
    end

    test "raises descriptively when an entry value is not a spec map" do
      assert_raise RuntimeError, ~r/must be a spec map/, fn ->
        non_spec_entry_yaml()
        |> tmp_path()
        |> CatalogData.entries()
      end
    end
  end

  # Helpers ------------------------------------------------------------------

  defp default_catalog_path do
    Path.join([
      :code.priv_dir(:flux_vale),
      "repo/seeds/catalog_data.yaml"
    ])
  end

  defp tmp_path(contents) do
    path =
      Path.join(System.tmp_dir!(), "catalog_data_test_#{System.unique_integer([:positive])}.yaml")

    File.write!(path, contents)
    path
  end

  defp unknown_field_yaml do
    """
    - category:
        name: Test
        slug: test
        description: Test
      apps:
        - name: TestApp
          slug: testapp
          tagline: Test
          description: Test
          icon_url: https://example.com/icon.svg
          source_url: https://example.com
          docs_url: https://example.com
          versions:
            - version: "1.0.0"
              image: test/image:1.0
              port: 8080
              default_cpu_cores: "0.5"
              default_memory_mb: 256
              default_storage_gb: 1
              release_notes: Test
              published_at: "2026-06-01T00:00:00Z"
              configurable_env_vars:
                BAD_FIELD:
                  labl: Has a typo
                  type: string
    """
  end

  defp unknown_type_yaml do
    """
    - category:
        name: Test
        slug: test
        description: Test
      apps:
        - name: TestApp
          slug: testapp
          tagline: Test
          description: Test
          icon_url: https://example.com/icon.svg
          source_url: https://example.com
          docs_url: https://example.com
          versions:
            - version: "1.0.0"
              image: test/image:1.0
              port: 8080
              default_cpu_cores: "0.5"
              default_memory_mb: 256
              default_storage_gb: 1
              release_notes: Test
              published_at: "2026-06-01T00:00:00Z"
              configurable_env_vars:
                BAD_TYPE:
                  label: Bad type
                  type: text
    """
  end

  defp non_mapping_yaml do
    """
    - category:
        name: Test
        slug: test
        description: Test
      apps:
        - name: TestApp
          slug: testapp
          tagline: Test
          description: Test
          icon_url: https://example.com/icon.svg
          source_url: https://example.com
          docs_url: https://example.com
          versions:
            - version: "1.0.0"
              image: test/image:1.0
              port: 8080
              default_cpu_cores: "0.5"
              default_memory_mb: 256
              default_storage_gb: 1
              release_notes: Test
              published_at: "2026-06-01T00:00:00Z"
              # Not a mapping — should be rejected.
              configurable_env_vars:
                - SMTP_HOST
                - SMTP_PORT
    """
  end

  defp non_spec_entry_yaml do
    """
    - category:
        name: Test
        slug: test
        description: Test
      apps:
        - name: TestApp
          slug: testapp
          tagline: Test
          description: Test
          icon_url: https://example.com/icon.svg
          source_url: https://example.com
          docs_url: https://example.com
          versions:
            - version: "1.0.0"
              image: test/image:1.0
              port: 8080
              default_cpu_cores: "0.5"
              default_memory_mb: 256
              default_storage_gb: 1
              release_notes: Test
              published_at: "2026-06-01T00:00:00Z"
              # Entry value is a scalar, not a spec map — should be rejected.
              configurable_env_vars:
                SMTP_HOST: just-a-string
    """
  end
end
