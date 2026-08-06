defmodule FluxVale.Billing.UsageMeteringTest do
  @moduledoc """
  Tests for allocation-based usage metering (fluxvale-bzf.4): the pure
  hours→credits math (`Billing.usage_for/3`), the `settle_pod/1` deduction +
  UsageRecord wiring, idempotency, and the no-op edge cases.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Accounts
  alias FluxVale.Billing
  alias FluxVale.Billing.UsageRecord
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod

  setup do
    user = build_user()
    org = personal_org(user)
    {:ok, wallet} = Billing.ensure_wallet(org)
    # Seed credits so there is a balance to deduct from.
    {:ok, _txn} = Billing.post(wallet, :credit, 10_000, :welcome)

    cluster =
      Cluster.create!(
        %{
          name: "Metering Cluster",
          slug: "metering-cluster-#{System.unique_integer([:positive])}",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1:12345"
        },
        actor: user
      )

    {:ok, user: user, org: org, wallet: wallet, cluster: cluster}
  end

  describe "usage_for/3 (pure math)" do
    # These tests assert specific credit values against a known rate table.
    # Pin the rates here so they don't break when production defaults change
    # (see fluxvale-bzf.11). The "respects the configured rate table" test
    # below overrides these pinned values to verify the override mechanism.
    setup do
      prev = Application.get_env(:flux_vale, :usage_rates)
      Application.put_env(:flux_vale, :usage_rates, cpu: 60, ram: 3, storage: 1)
      on_exit(fn -> Application.put_env(:flux_vale, :usage_rates, prev) end)
      :ok
    end

    test "computes three-dimension hours and ceiling-rounded credits" do
      pod = pod_struct(cpu_cores: "0.5", memory_mb: 256, storage_gb: 10)

      usage =
        Billing.usage_for(
          pod,
          ~U[2026-01-01 00:00:00Z],
          ~U[2026-01-01 02:00:00Z]
        )

      # 2 elapsed hours.
      assert Decimal.to_float(usage.cpu_hours) == 1.0
      assert Decimal.to_float(usage.ram_hours) == 0.5
      assert Decimal.to_float(usage.storage_hours) == 20.0
      # 1.0*60 + 0.5*3 + 20.0*1 = 81.5 -> ceil = 82
      assert usage.credits == 82
    end

    test "rounds credits up to the next whole credit" do
      # 0.5 cpu for 15 min -> cpu_hours 0.125 -> 0.125*60 = 7.5; ram negligible.
      pod = pod_struct(cpu_cores: "0.5", memory_mb: 256, storage_gb: 0)

      usage =
        Billing.usage_for(
          pod,
          ~U[2026-01-01 00:00:00Z],
          ~U[2026-01-01 00:15:00Z]
        )

      assert usage.credits == 8
    end

    test "zero allocation yields zero credits" do
      pod = pod_struct(cpu_cores: "0", memory_mb: 0, storage_gb: 0)

      usage =
        Billing.usage_for(
          pod,
          ~U[2026-01-01 00:00:00Z],
          ~U[2026-01-01 01:00:00Z]
        )

      assert usage.credits == 0
    end

    test "respects the configured rate table" do
      # Override rates for the duration of the test.
      prev = Application.get_env(:flux_vale, :usage_rates)
      Application.put_env(:flux_vale, :usage_rates, cpu: 100, ram: 10, storage: 2)

      try do
        pod = pod_struct(cpu_cores: "1", memory_mb: 1024, storage_gb: 5)

        usage =
          Billing.usage_for(
            pod,
            ~U[2026-01-01 00:00:00Z],
            ~U[2026-01-01 01:00:00Z]
          )

        # 1*100 + 1*10 + 5*2 = 120
        assert usage.credits == 120
      after
        Application.put_env(:flux_vale, :usage_rates, prev)
      end
    end
  end

  describe "settle_pod/1" do
    test "deducts credits and writes a UsageRecord linking the transaction", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      running_since = DateTime.add(DateTime.utc_now(), -3600, :second)
      pod = seed_pod(user, cluster, running_since: running_since)

      balance_before = Billing.balance(wallet)

      assert {:ok, %{usage_record: ur}} = Billing.settle_pod(pod)

      assert Billing.balance(wallet) == balance_before - ur.credits
      assert ur.pod_id == pod.id
      assert ur.wallet_id == wallet.id
      assert ur.period_start == running_since
      assert DateTime.after?(ur.period_end, running_since)
      assert ur.credit_transaction_id
      # The stored credits match a fresh computation over the record's own bounds.
      assert ur.credits ==
               Billing.usage_for(pod, ur.period_start, ur.period_end).credits
    end

    test "is a no-op when running_since is nil", %{user: user, cluster: cluster} do
      pod = seed_pod(user, cluster, running_since: nil)
      assert {:ok, :noop} = Billing.settle_pod(pod)
    end

    test "is a no-op when a metering anchor is in the future (non-positive interval)", %{
      user: user,
      cluster: cluster
    } do
      # settle_pod re-reads anchors from the DB; a future anchor yields zero
      # elapsed (interval_hours else branch) so the settlement no-ops.
      future = DateTime.add(DateTime.utc_now(), 3600, :second)
      pod = seed_pod(user, cluster, running_since: future, storage_metering_since: future)
      assert {:ok, :noop} = Billing.settle_pod(pod)
    end

    test "re-reads running_since from the DB after the lock (ignores a stale in-memory struct)",
         %{
           user: user,
           wallet: wallet,
           cluster: cluster
         } do
      pod =
        seed_pod(user, cluster, running_since: DateTime.add(DateTime.utc_now(), -3600, :second))

      balance_before = Billing.balance(wallet)

      # Hand settle_pod a struct whose running_since is in the FUTURE. A
      # stale-trusting impl would no-op (period_end precedes running_since); the
      # fix re-reads from the DB (running_since = 1h ago) and deducts a real
      # interval — the property that prevents overlapping double-charges when
      # two callers race on the same pod.
      stale = %{pod | running_since: DateTime.add(DateTime.utc_now(), 3600, :second)}
      assert {:ok, %{}} = Billing.settle_pod(stale)
      assert Billing.balance(wallet) < balance_before
    end

    test "returns an error when the pod's user has no org (no wallet)", %{cluster: cluster} do
      orgless_user =
        build_user(%{email: "orgless-#{System.unique_integer([:positive])}@example.com"})

      pod =
        seed_pod(orgless_user, cluster, running_since: DateTime.add(DateTime.utc_now(), -3600, :second))

      assert {:error, :no_org_for_user} = Billing.settle_pod(pod)
    end

    test "usage record idempotency key is unique per wallet", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      pod = seed_pod(user, cluster, running_since: DateTime.utc_now())

      attrs = %{
        pod_id: pod.id,
        wallet_id: wallet.id,
        period_start: ~U[2026-01-01 00:00:00Z],
        period_end: ~U[2026-01-01 01:00:00Z],
        cpu_hours: Decimal.new("1"),
        ram_hours: Decimal.new("0"),
        storage_hours: Decimal.new("0"),
        credits: 60,
        idempotency_key: "pod:duplicate:2026-01-01T00:00:00Z"
      }

      assert {:ok, _first} =
               UsageRecord
               |> Ash.Changeset.for_create(:create, attrs)
               |> Ash.create(authorize?: false)

      assert {:error, %Ash.Error.Invalid{}} =
               UsageRecord
               |> Ash.Changeset.for_create(:create, attrs)
               |> Ash.create(authorize?: false)
    end
  end

  # Helpers

  defp personal_org(user) do
    {:ok, org, _created?} = Accounts.provision_personal_org(user)
    org
  end

  # A Pod struct with only the fields usage_for/settle_pod read. Avoids the cost
  # of a full create action for pure-math assertions.
  defp pod_struct(overrides) do
    cpu = Keyword.get(overrides, :cpu_cores, "0.5")
    mem = Keyword.get(overrides, :memory_mb, 256)
    storage = Keyword.get(overrides, :storage_gb, 0)

    %Pod{
      id: Ecto.UUID.generate(),
      cpu_cores: Decimal.new(cpu),
      memory_mb: mem,
      storage_gb: storage
    }
  end

  defp seed_pod(user, cluster, overrides) do
    running_since = Keyword.get(overrides, :running_since, DateTime.utc_now())

    Ash.Seed.seed!(Pod, %{
      name: "metered",
      slug: "metered-#{System.unique_integer([:positive])}",
      subdomain: "metered",
      status: :running,
      cpu_cores: Decimal.new("0.5"),
      memory_mb: 256,
      storage_gb: 0,
      sftp_enabled: false,
      env_vars: %{},
      user_id: user.id,
      cluster_id: cluster.id,
      image: "nginx:alpine",
      port: 80,
      running_since: running_since,
      storage_metering_since: Keyword.get(overrides, :storage_metering_since)
    })
  end
end
