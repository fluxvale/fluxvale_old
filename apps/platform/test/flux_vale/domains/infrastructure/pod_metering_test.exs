defmodule FluxVale.Infrastructure.PodMeteringTest do
  @moduledoc """
  Tests for the Pod metering wiring (fluxvale-bzf.4 PR 2): the `running_since`
  anchor is set/cleared on status transitions, and the AshOban-triggered
  `:settle_usage` action deducts usage and advances the anchor. fluxvale-06h
  adds a second anchor `storage_metering_since` that persists across stop/start
  so storage keeps billing while a pod is stopped.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Accounts
  alias FluxVale.Billing
  alias FluxVale.Billing.UsageRecord
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod

  require Ash.Query

  setup do
    user = build_user()
    org = personal_org(user)
    {:ok, wallet} = Billing.ensure_wallet(org)
    {:ok, _txn} = Billing.post(wallet, :credit, 10_000, :welcome)

    cluster =
      Cluster.create!(
        %{
          name: "Pod Metering Cluster",
          slug: "pod-metering-#{System.unique_integer([:positive])}",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1:12345"
        },
        actor: user
      )

    pod =
      Pod.create!(
        %{name: "Metered App", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
        actor: user
      )

    {:ok, user: user, wallet: wallet, cluster: cluster, pod: pod}
  end

  describe "running_since anchor" do
    test "is set when the pod enters :running", %{pod: pod} do
      assert is_nil(pod.running_since)

      {:ok, deploying} = transition(pod, :deploying)
      assert is_nil(deploying.running_since)

      {:ok, starting} = transition(deploying, :starting)
      assert is_nil(starting.running_since)

      {:ok, running} = transition(starting, :running)
      assert running.running_since
    end

    test "is cleared when the pod leaves :running (stop)", %{pod: pod} do
      {:ok, running} = run_to_running(pod)
      assert running.running_since

      {:ok, stopped} = transition(running, :stopped)
      assert is_nil(stopped.running_since)
    end

    test "resets when a stopped pod restarts", %{pod: pod} do
      {:ok, running} = run_to_running(pod)
      first_run = running.running_since

      {:ok, stopped} = transition(running, :stopped)
      assert is_nil(stopped.running_since)

      # stopped -> starting -> running begins a fresh billable interval.
      {:ok, starting} = transition(stopped, :starting)
      {:ok, restarted} = transition(starting, :running)
      assert DateTime.after?(restarted.running_since, first_run)
    end
  end

  describe ":settle_usage action" do
    # Seeded with a backdated running_since because the settle math truncates
    # elapsed time to whole seconds — an immediate settle after the transition
    # would see zero elapsed and no-op. In production the 15-min cron always
    # gives a meaningful interval.
    test "deducts usage and advances running_since", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      pod = running_pod(user, cluster, since: DateTime.add(DateTime.utc_now(), -3600, :second))
      anchor_before = pod.running_since
      balance_before = Billing.balance(wallet)

      {:ok, settled} = settle(pod)

      assert Billing.balance(wallet) < balance_before
      assert DateTime.after?(settled.running_since, anchor_before)
    end

    test "a second immediate settlement is a no-op (anchor prevents re-charge)", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      pod = running_pod(user, cluster, since: DateTime.add(DateTime.utc_now(), -3600, :second))

      {:ok, first} = settle(pod)
      anchor_after_first = first.running_since
      balance_after_first = Billing.balance(wallet)

      # No time has elapsed since the first settlement advanced the anchor.
      {:ok, second} = settle(first)

      assert Billing.balance(wallet) == balance_after_first
      assert second.running_since == anchor_after_first
    end

    test "stopping after running settles the final interval", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      pod = running_pod(user, cluster, since: DateTime.add(DateTime.utc_now(), -3600, :second))
      balance_before_stop = Billing.balance(wallet)

      {:ok, stopped} = transition(pod, :stopped)

      # The stop transition's SetRunningSince settled the [running_since, now]
      # interval and cleared the anchor.
      assert Billing.balance(wallet) < balance_before_stop
      assert is_nil(stopped.running_since)
    end

    test "the action errors (not crashes) when settlement fails (no wallet)", %{
      cluster: cluster
    } do
      orgless_user =
        build_user(%{email: "orgless-#{System.unique_integer([:positive])}@example.com"})

      pod =
        running_pod(orgless_user, cluster, since: DateTime.add(DateTime.utc_now(), -3600, :second))

      assert {:error, _reason} = settle(pod)
    end

    test "a stop transition is not blocked when settlement fails (no wallet); the anchor is cleared",
         %{
           cluster: cluster
         } do
      orgless_user =
        build_user(%{email: "orgless-#{System.unique_integer([:positive])}@example.com"})

      pod =
        running_pod(orgless_user, cluster, since: DateTime.add(DateTime.utc_now(), -3600, :second))

      # Settlement fails (logged), but the stop must still succeed and clear the anchor.
      assert {:ok, stopped} = transition(pod, :stopped)
      assert is_nil(stopped.running_since)
    end
  end

  describe "storage_metering_since anchor (fluxvale-06h)" do
    test "is seeded on first entry to :running and equals running_since", %{pod: pod} do
      {:ok, running} = run_to_running(pod)

      assert running.storage_metering_since
      # Seeded together on the first deploy.
      assert running.storage_metering_since == running.running_since
    end

    test "storage is billed while running (three-dimension regression)", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

      pod =
        running_pod(user, cluster,
          since: hour_ago,
          storage_metering_since: hour_ago,
          storage_gb: 10
        )

      balance_before = Billing.balance(wallet)
      {:ok, _settled} = settle(pod)

      assert Billing.balance(wallet) < balance_before

      assert record = latest_usage_record(pod)
      # CPU/RAM and storage all accrue while running.
      assert Decimal.positive?(record.cpu_hours)
      assert Decimal.positive?(record.storage_hours)
    end

    test "stop clears running_since but ADVANCES storage_metering_since", %{
      user: user,
      cluster: cluster
    } do
      hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

      pod =
        running_pod(user, cluster,
          since: hour_ago,
          storage_metering_since: hour_ago,
          storage_gb: 10
        )

      {:ok, stopped} = transition(pod, :stopped)

      # CPU/RAM billing stops (anchor cleared); storage anchor advances to the
      # settled period end so storage keeps billing while stopped.
      assert is_nil(stopped.running_since)
      assert DateTime.after?(stopped.storage_metering_since, hour_ago)
    end

    test "periodic settle while STOPPED posts a storage-only charge (no CPU/RAM)", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

      pod =
        running_pod(user, cluster,
          status: :stopped,
          since: nil,
          storage_metering_since: hour_ago,
          storage_gb: 10
        )

      balance_before = Billing.balance(wallet)
      anchor_before = pod.storage_metering_since

      {:ok, settled} = settle(pod)

      assert Billing.balance(wallet) < balance_before
      assert DateTime.after?(settled.storage_metering_since, anchor_before)

      assert record = latest_usage_record(pod)
      # CPU/RAM zero (running_since nil); storage positive.
      assert Decimal.eq?(record.cpu_hours, 0)
      assert Decimal.eq?(record.ram_hours, 0)
      assert Decimal.positive?(record.storage_hours)
    end

    test "a stopped settle is a no-op when storage_gb is zero", %{
      user: user,
      wallet: wallet,
      cluster: cluster
    } do
      hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

      pod =
        running_pod(user, cluster,
          status: :stopped,
          since: nil,
          storage_metering_since: hour_ago,
          storage_gb: 0
        )

      balance_before = Billing.balance(wallet)
      {:ok, settled} = settle(pod)

      assert Billing.balance(wallet) == balance_before
      # Anchor not advanced when nothing was settled.
      assert settled.storage_metering_since == hour_ago
    end

    test "restart does NOT reset storage_metering_since (billing spans the stop)", %{
      user: user,
      cluster: cluster
    } do
      hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

      pod =
        running_pod(user, cluster,
          since: hour_ago,
          storage_metering_since: hour_ago,
          storage_gb: 10
        )

      {:ok, stopped} = transition(pod, :stopped)
      storage_after_stop = stopped.storage_metering_since

      # stopped -> starting -> running: running_since resets to now, but the
      # storage anchor persists unbroken across the stop.
      {:ok, starting} = transition(stopped, :starting)
      {:ok, restarted} = transition(starting, :running)

      assert DateTime.after?(restarted.running_since, hour_ago)
      assert restarted.storage_metering_since == storage_after_stop
    end
  end

  # Helpers

  defp personal_org(user) do
    {:ok, org, _created?} = Accounts.provision_personal_org(user)
    org
  end

  defp run_to_running(pod) do
    {:ok, deploying} = transition(pod, :deploying)
    {:ok, starting} = transition(deploying, :starting)
    transition(starting, :running)
  end

  defp transition(pod, status) do
    pod
    |> Ash.Changeset.for_update(:update_status, %{status: status}, authorize?: false)
    |> Ash.update()
  end

  defp settle(pod) do
    pod
    |> Ash.Changeset.for_update(:settle_usage, %{}, authorize?: false)
    |> Ash.update()
  end

  defp running_pod(user, cluster, opts) do
    Ash.Seed.seed!(Pod, %{
      name: "metered",
      slug: "metered-#{System.unique_integer([:positive])}",
      subdomain: "metered",
      status: Keyword.get(opts, :status, :running),
      cpu_cores: Decimal.new(Keyword.get(opts, :cpu_cores, "0.5")),
      memory_mb: Keyword.get(opts, :memory_mb, 256),
      storage_gb: Keyword.get(opts, :storage_gb, 0),
      sftp_enabled: false,
      env_vars: %{},
      user_id: user.id,
      cluster_id: cluster.id,
      image: "nginx:alpine",
      port: 80,
      running_since: Keyword.get(opts, :since),
      storage_metering_since: Keyword.get(opts, :storage_metering_since)
    })
  end

  defp latest_usage_record(pod) do
    UsageRecord
    |> Ash.Query.for_read(:read, %{})
    |> Ash.Query.filter(pod_id == ^pod.id)
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read!(authorize?: false)
    |> List.first()
  end
end
