defmodule FluxVale.Repo.Migrations.AddUsernameToUsers do
  @moduledoc """
  Adds the `username` column to `users`.

  Populated as NOT NULL with a safe backfill: existing rows get a value derived
  from their email local-part (sanitized) plus a short id slice for guaranteed
  uniqueness, so the migration does not fail on a non-empty table.
  """

  use Ecto.Migration

  # NOTE: `mix ash.codegen` also emitted an `alter table(:pods)` block making
  # cluster_id/port/image nullable. That drift is the known recurring cost of
  # the derived-field snapshot-omission pattern (see apps/platform/AGENTS.md);
  # it is intentionally dropped here, and the regenerated pods snapshot deleted.

  def up do
    alter table(:users) do
      add :username, :text
    end

    # Backfill existing rows (pre-launch: dev/staging users only) from the email
    # local-part, suffixed with the first 8 chars of the uuid for uniqueness.
    # TRIM/LEFT mirror the app's sanitize_username (no leading/trailing hyphens,
    # capped to the 39-char max) so backfilled rows pass the app validation too.
    execute """
    UPDATE users
    SET username = LEFT(
      TRIM(
        BOTH '-' FROM CONCAT(
          LOWER(REGEXP_REPLACE(SPLIT_PART(email, '@', 1), '[^a-zA-Z0-9]+', '-', 'g')),
          '-',
          SUBSTRING(id::text, 1, 8)
        )
      ),
      39
    )
    WHERE username IS NULL
    """

    alter table(:users) do
      modify :username, :text, null: false
    end

    create unique_index(:users, [:username], name: "users_unique_username_index")
  end

  def down do
    drop_if_exists unique_index(:users, [:username], name: "users_unique_username_index")

    alter table(:users) do
      remove :username
    end
  end
end
