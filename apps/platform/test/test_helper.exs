Mimic.copy(FluxVale.Mailer)
Mimic.copy(Kubereq)
Mimic.copy(Kubereq.Kubeconfig)
Mimic.copy(File)
Mimic.copy(Req)

# Exclude K8s integration tests by default (run with --include k8s_integration)
ExUnit.start(exclude: [:k8s_integration])
Ecto.Adapters.SQL.Sandbox.mode(FluxVale.Repo, :manual)
