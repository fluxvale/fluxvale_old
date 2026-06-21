# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# All seed logic lives in `FluxVale.Seeds` so it can be exercised from
# tests as well as this script. The module uses the get-or-create pattern
# (see its moduledoc for why upsert identities don't work) and is fully
# idempotent — safe to re-run any number of times.

FluxVale.Seeds.run()
