defmodule FluxValeWeb.Controllers.AppVersionApiTest do
  @moduledoc """
  JSON:API exposure of `AppVersion.configurable_env_vars`.

  Verifies the schema attribute is serialized in `app_version` responses
  (get + index) for authenticated users, and that the default empty map
  is exposed when no schema is declared.
  """
  use FluxValeWeb.ConnCase, async: true

  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Identity.User

  setup %{conn: conn} do
    user = Ash.Seed.seed!(User, %{email: "catalog-api@example.com"})

    category = Ash.Seed.seed!(Category, %{name: "Cat", slug: "cat", description: "d"})
    app = Ash.Seed.seed!(App, %{name: "App", slug: "app", category_id: category.id})

    {:ok, conn: conn, user: user, app: app}
  end

  defp authenticate(conn, user), do: Plug.Conn.put_session(conn, :user_id, user.id)

  defp schema do
    %{
      "SMTP_HOST" => %{
        label: "SMTP Host",
        description: "SMTP server hostname",
        type: :string,
        required: false,
        default: "",
        secret: false
      },
      "SMTP_PORT" => %{
        label: "SMTP Port",
        description: "SMTP server port",
        type: :integer,
        required: false,
        default: 587,
        secret: false
      },
      "ENABLE_TLS" => %{
        label: "Enable TLS",
        description: "Use TLS",
        type: :boolean,
        required: false,
        default: true,
        secret: false
      }
    }
  end

  describe "GET /api/json/app-versions/:id" do
    test "exposes configurable_env_vars in attributes", %{conn: conn, user: user, app: app} do
      version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "1.0",
            image: "example/app:1.0",
            port: 8080,
            configurable_env_vars: schema()
          },
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/app-versions/#{version.id}")

      body = json_response(conn, 200)
      serialized = body["data"]["attributes"]["configurable_env_vars"]

      # Env-var name keys stay strings; inner atom keys/types serialize to strings.
      assert serialized["SMTP_HOST"]["label"] == "SMTP Host"
      assert serialized["SMTP_HOST"]["type"] == "string"
      assert serialized["SMTP_HOST"]["secret"] == false
      assert serialized["SMTP_PORT"]["type"] == "integer"
      assert serialized["SMTP_PORT"]["default"] == 587
      assert serialized["ENABLE_TLS"]["type"] == "boolean"
      assert serialized["ENABLE_TLS"]["default"] == true
    end

    test "returns an empty object when no schema is defined", %{conn: conn, user: user, app: app} do
      version =
        AppVersion.create!(
          %{app_id: app.id, version: "2.0", image: "example/app:2.0", port: 8080},
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/app-versions/#{version.id}")

      body = json_response(conn, 200)
      assert body["data"]["attributes"]["configurable_env_vars"] == %{}
    end
  end

  describe "GET /api/json/app-versions (index)" do
    test "includes configurable_env_vars for the created version", %{
      conn: conn,
      user: user,
      app: app
    } do
      version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "1.0",
            image: "example/app:1.0",
            port: 8080,
            configurable_env_vars: schema()
          },
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/app-versions")

      body = json_response(conn, 200)

      # The shared test DB may contain other versions; find ours by id.
      found = Enum.find(body["data"], &(&1["id"] == version.id))
      assert found["attributes"]["configurable_env_vars"]["SMTP_HOST"]["type"] == "string"
    end
  end
end
