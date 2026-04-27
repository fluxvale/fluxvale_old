# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     FluxVale.Repo.insert!(%FluxVale.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias FluxVale.Infrastructure.Cluster

case Cluster.get_by_slug("local-dev") do
  {:ok, _cluster} ->
    :ok

  {:error, _} ->
    Cluster.create!(%{
      name: "Local Development",
      slug: "local-dev",
      provider: :kind,
      region: "local",
      environment: :local,
      api_endpoint: "https://127.0.0.1",
      kubeconfig_path: ".kube/fluxvale-dev-kubeconfig.yaml"
    })
end
