defmodule FluxVale.Billing.Operations do
  @moduledoc """
  Billing operations: wallet provisioning, ledger posting, and balance reads.

  These are the system-facing entry points the rest of the billing epic calls.
  The `FluxVale.Billing` domain exposes them as `defdelegate`s so it stays a
  clean interface — the orchestration lives here.

  All operations run with `authorize?: false` (mirrors the `Accounts`
  membership-provisioning pattern): actors may read their own org's wallet and
  transactions, but only the billing machinery posts credits or provisions
  wallets.
  """

  alias FluxVale.Accounts.Membership
  alias FluxVale.Accounts.Organization
  alias FluxVale.Billing.CreditTransaction
  alias FluxVale.Billing.UsageRecord
  alias FluxVale.Billing.Wallet
  alias FluxVale.Infrastructure.Pod

  require Ash.Query

  ## Wallet provisioning

  @doc """
  Ensures an organization has a wallet, creating one if none exists.

  Idempotent: returns the existing wallet (`{:ok, wallet}`) if the org already
  has one. System operation — runs with `authorize?: false`.
  """
  @spec ensure_wallet(Organization.t()) :: {:ok, Wallet.t()} | {:error, term()}
  def ensure_wallet(%Organization{} = org) do
    case wallet_for_org(org) do
      {:ok, wallet} -> {:ok, wallet}
      :none -> create_wallet(org)
    end
  end

  @doc """
  Bang variant of `ensure_wallet/1`.
  """
  @spec ensure_wallet!(Organization.t()) :: Wallet.t()
  def ensure_wallet!(%Organization{} = org) do
    {:ok, wallet} = ensure_wallet(org)
    wallet
  end

  ## Ledger posting

  @doc """
  Posts a credit or uncredit against a wallet's ledger.

  `type` is `:credit` (adds `amount` to the balance) or `:uncredit` (removes
  `amount`). The `amount` is always treated as a magnitude — its sign is applied
  from `type` — so a caller cannot accidentally invert a posting by passing a
  negative.

  ## Idempotency

  Pass `idempotency_key: "..."` to make the post idempotent: if a transaction
  with that key already exists for the wallet, it is returned unchanged instead
  of double-posting. This is essential for retried payment webhooks (`bzf.3`)
  and idempotent metering (`bzf.4`). A unique `(wallet_id, idempotency_key)`
  identity backs this at the database level, so a truly concurrent duplicate is
  rejected rather than corrupting the ledger. Postings without a key are always
  inserted (e.g. one-off welcome credits).

  System operation — runs with `authorize?: false`.
  """
  @spec post(
          Wallet.t(),
          CreditTransaction.Type.t(),
          pos_integer(),
          CreditTransaction.Reason.t(),
          keyword()
        ) ::
          {:ok, CreditTransaction.t()} | {:error, term()}
  def post(%Wallet{} = wallet, type, amount, reason, opts \\ []) do
    idempotency_key = Keyword.get(opts, :idempotency_key)
    signed = signed_amount(type, amount)

    with :none <- existing_for_key(wallet, idempotency_key) do
      create_transaction(wallet, signed, type, reason, idempotency_key)
    end
  end

  @doc """
  Loads and returns the wallet's current balance (the `sum` of its ledger).

  A wallet with no transactions has a balance of `0`.
  """
  @spec balance(Wallet.t()) :: integer()
  def balance(%Wallet{} = wallet) do
    wallet = Ash.load!(wallet, :balance, authorize?: false)
    wallet.balance || 0
  end

  ## Welcome credits

  @doc """
  Grants the configured welcome-credit amount to an organization's wallet.

  Reads `:welcome_credit_amount` from app env (default 1000). Creates the wallet
  if none exists, then posts a `:credit` / `:welcome` transaction. No
  idempotency key — the caller is responsible for calling this only on
  first-time org creation (enforced by the `created?` flag from
  `Accounts.provision_personal_org/1`).

  System operation — runs with `authorize?: false`.
  """
  @spec grant_welcome_credits(Organization.t()) ::
          {:ok, CreditTransaction.t()} | {:error, term()}
  def grant_welcome_credits(%Organization{} = org) do
    amount = Application.get_env(:flux_vale, :welcome_credit_amount, 300)
    wallet = ensure_wallet!(org)
    post(wallet, :credit, amount, :welcome)
  end

  ## Usage metering

  @doc """
  Settles usage for a single Pod.

  Computes the billable hours across the three allocation dimensions for the
  interval since the pod's metering anchors and converts them to an integer
  credit spend via the configured rate table, posts a `:usage` `:uncredit`
  against the owning org's `Wallet`, and writes a `UsageRecord` linking the
  resulting `CreditTransaction`.

  Two anchors drive metering (fluxvale-06h):
    - `running_since` — CPU/RAM accrue over `[running_since, now]`. Nil while the
      pod is stopped (CPU/RAM billing stops on stop).
    - `storage_metering_since` — storage accrues over `[storage_metering_since,
      now]`. Persists across stop/start because the PVC still exists.

  While running the two anchors are equal, so a settlement covers one interval;
  while stopped only the storage anchor is active (storage-only charge).

  This function does **not** mutate the Pod. The caller — the Pod's
  `:settle_usage` action change (periodic) or the stop-transition change — is
  responsible for advancing each settled anchor to the returned `:period_end`
  (or clearing `running_since` on stop). The deduction and the caller's anchor
  advances commit atomically together: `settle_pod/1`'s `Ash.create` calls run
  inside the calling action's transaction, so a failed commit rolls back both
  the deduction and (by leaving the anchors un-advanced) prevents a re-charge
  on the next tick.

  Returns:
    - `{:ok, %{period_end: dt, usage_record: rec, settled_anchors: [...]}}` on a
      successful settlement. `settled_anchors` lists which anchors were used
      (`:running_since` and/or `:storage_metering_since`) so the caller advances
      exactly those.
    - `{:ok, :noop}` when the pod is not billable this period (no active anchor,
      non-positive elapsed, or zero computed credits)
    - `{:error, term()}` on failure

  System operation — runs with `authorize?: false`.
  """
  @spec settle_pod(Pod.t()) :: {:ok, map()} | {:ok, :noop} | {:error, term()}
  def settle_pod(%Pod{id: pod_id}) do
    # Acquire the transaction-scoped advisory lock FIRST, then RE-READ
    # both metering anchors from the DB. Without the re-read, two concurrent
    # settlers (the periodic :settle_usage trigger vs a stop/error transition)
    # could both hold stale anchors captured before the lock and settle
    # overlapping intervals — double-charging. The lock serializes them; the
    # re-read ensures the second sees the first's committed advance. Held until
    # the calling action's transaction commits (or the ExUnit sandbox txn, in
    # tests).
    FluxVale.Repo.query!("SELECT pg_advisory_xact_lock(hashtext($1))", [pod_id])

    case FluxVale.Repo.get(Pod, pod_id) do
      # coveralls-ignore-next-line - defensive: pod deleted between trigger load and settle
      nil -> {:ok, :noop}
      %Pod{running_since: nil, storage_metering_since: nil} -> {:ok, :noop}
      %Pod{} = fresh_pod -> settle_window(fresh_pod)
    end
  end

  defp settle_window(%Pod{} = pod) do
    period_end = DateTime.utc_now()

    run_hours = interval_hours(pod.running_since, period_end)
    storage_hours = interval_hours(pod.storage_metering_since, period_end)

    if zero?(run_hours) and zero?(storage_hours) do
      {:ok, :noop}
    else
      settle_billable_window(pod, period_end, run_hours, storage_hours)
    end
  end

  defp settle_billable_window(pod, period_end, run_hours, storage_hours) do
    hours = hours_for(pod, run_hours, storage_hours)
    credits = compute_credits(hours)

    if credits > 0,
      do: settle_with_anchors(pod, hours, period_end, credits, run_hours, storage_hours),
      else: {:ok, :noop}
  end

  defp settle_with_anchors(pod, hours, period_end, credits, run_hours, storage_hours) do
    settled_anchors = settled_anchors(run_hours, storage_hours)
    # period_start bounds the CPU/RAM interval (the dominant dimension) when the
    # pod is running, so credits recompute exactly via usage_for/3. When only
    # storage is settled (stopped/error pod) it bounds the storage interval. In
    # the narrow post-restart window where the two anchors diverge (≤ one settle
    # tick, since the periodic trigger keeps them ~aligned), CPU/RAM recomputes
    # exactly and storage_hours reflects its own slightly-earlier anchor — a
    # known approximation to revisit when bzf.6 (invoices) lands. See fluxvale-06h.
    period_start = period_start_for(pod, settled_anchors)

    settle_interval(pod, period_start, period_end, hours, credits, settled_anchors)
  end

  # settled_anchors lists :running_since first when present, so this matches the
  # CPU/RAM window when running and the storage window otherwise.
  defp period_start_for(pod, [:running_since | _rest]), do: pod.running_since
  defp period_start_for(pod, [:storage_metering_since | _rest]), do: pod.storage_metering_since

  defp hours_for(pod, run_hours, storage_hours) do
    %{
      cpu_hours: Decimal.mult(pod.cpu_cores, run_hours),
      ram_hours:
        pod.memory_mb
        |> Decimal.new()
        |> Decimal.div(Decimal.new(1024))
        |> Decimal.mult(run_hours),
      storage_hours:
        pod.storage_gb
        |> Decimal.new()
        |> Decimal.mult(storage_hours)
    }
  end

  # Lists which anchors actually drove a positive interval this settlement, so
  # the caller advances exactly those.
  defp settled_anchors(run_hours, storage_hours) do
    [:running_since, :storage_metering_since]
    |> Enum.zip([run_hours, storage_hours])
    |> Enum.filter(fn {_anchor, hours} -> not zero?(hours) end)
    |> Enum.map(&elem(&1, 0))
  end

  defp zero?(decimal), do: Decimal.eq?(decimal, Decimal.new(0))

  # Elapsed hours over [anchor, period_end]. Returns 0 for a nil anchor or a
  # non-positive interval, so a stopped pod (running_since nil) contributes zero
  # CPU/RAM while storage still accrues from its own anchor.
  defp interval_hours(nil, _period_end), do: Decimal.new(0)

  defp interval_hours(anchor, period_end) do
    if DateTime.after?(period_end, anchor) do
      period_end
      |> DateTime.diff(anchor, :second)
      |> Decimal.new()
      |> Decimal.div(Decimal.new(3600))
    else
      Decimal.new(0)
    end
  end

  @doc """
  Computes the billable usage for a Pod over `[period_start, period_end]`.

  Returns a map with the three dimension-hours (Decimal) and the integer credit
  spend (ceiling of rate×hours). Deterministic in its inputs given the current
  `:usage_rates` config (it reads app env, so changing the rate table between
  calls changes the result). Exposed so metering math is precisely testable and so `bzf.6` (invoices/reports) can recompute usage from
  stored period bounds without re-running the deduction.
  """
  @spec usage_for(Pod.t(), DateTime.t(), DateTime.t()) :: map()
  def usage_for(%Pod{} = pod, period_start, period_end) do
    hours = compute_hours(pod, period_start, period_end)
    credits = compute_credits(hours)

    %{
      cpu_hours: hours.cpu_hours,
      ram_hours: hours.ram_hours,
      storage_hours: hours.storage_hours,
      credits: credits
    }
  end

  ## Internals

  defp signed_amount(:credit, amount), do: abs(amount)
  defp signed_amount(:uncredit, amount), do: -abs(amount)

  defp wallet_for_org(%Organization{} = org) do
    query =
      Wallet
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(organization_id == ^org.id)
      |> Ash.Query.limit(1)

    case Ash.read(query, authorize?: false) do
      {:ok, [wallet | _rest]} -> {:ok, wallet}
      {:ok, []} -> :none
      # coveralls-ignore-next-line - defensive: only triggers on a DB read failure
      {:error, error} -> {:error, error}
    end
  end

  defp create_wallet(%Organization{} = org) do
    Wallet
    |> Ash.Changeset.for_create(:create, %{organization_id: org.id})
    |> Ash.create(authorize?: false)
  end

  # Returns `{:ok, txn}` if an idempotent transaction already exists for the key
  # (idempotent hit), `:none` if none exists or no key was supplied. A concurrent
  # duplicate insert is caught by the unique identity and surfaces as an error
  # (the correct failure mode) rather than double-posting.
  defp existing_for_key(%Wallet{}, nil), do: :none

  defp existing_for_key(%Wallet{} = wallet, key) do
    query =
      CreditTransaction
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(wallet_id == ^wallet.id and idempotency_key == ^key)
      |> Ash.Query.limit(1)

    case Ash.read(query, authorize?: false) do
      {:ok, [txn | _rest]} -> {:ok, txn}
      {:ok, []} -> :none
      # coveralls-ignore-next-line - defensive: only triggers on a DB read failure
      {:error, error} -> {:error, error}
    end
  end

  defp create_transaction(%Wallet{} = wallet, amount, type, reason, key) do
    CreditTransaction
    |> Ash.Changeset.for_create(:create, %{
      wallet_id: wallet.id,
      amount: amount,
      type: type,
      reason: reason,
      idempotency_key: key
    })
    |> Ash.create(authorize?: false)
  end

  ## Usage metering internals

  # Posts the :usage uncredit and writes the UsageRecord in a single transaction
  # so the deduction and its audit record commit atomically (and roll back
  # together on failure). When called inside a Pod action's transaction, this
  # nests as a savepoint — still atomic with the caller's running_since advance.
  # Posts the :usage uncredit and writes the UsageRecord. No explicit
  # transaction here: settle_pod/1 is always invoked from within a Pod action
  # (the :settle_usage trigger action, or the stop :update_status transition),
  # whose own transaction makes the deduction, the UsageRecord, and the
  # caller's running_since advance atomic together. In tests the ExUnit sandbox
  # provides the same. A failure rolls back all three, so a retried job re-settles
  # the same interval without double-charging.
  defp settle_interval(pod, period_start, period_end, usage, credits, settled_anchors) do
    idempotency_key = "pod:#{pod.id}:#{DateTime.to_iso8601(period_end)}"

    with {:ok, wallet} <- pod_wallet(pod),
         {:ok, txn} <-
           post(wallet, :uncredit, credits, :usage, idempotency_key: idempotency_key),
         {:ok, usage_record} <-
           create_usage_record(
             pod,
             wallet,
             txn,
             period_start,
             period_end,
             usage,
             credits,
             idempotency_key
           ) do
      {:ok, %{period_end: period_end, usage_record: usage_record, settled_anchors: settled_anchors}}
    end
  end

  defp create_usage_record(pod, wallet, txn, period_start, period_end, usage, credits, idempotency_key) do
    UsageRecord
    |> Ash.Changeset.for_create(:create, %{
      pod_id: pod.id,
      wallet_id: wallet.id,
      period_start: period_start,
      period_end: period_end,
      cpu_hours: usage.cpu_hours,
      ram_hours: usage.ram_hours,
      storage_hours: usage.storage_hours,
      credits: credits,
      credit_transaction_id: txn.id,
      idempotency_key: idempotency_key
    })
    |> Ash.create(authorize?: false)
  end

  # Resolves the Wallet for a Pod's owner: pod → user → membership → org → wallet.
  # MVP assumes one personal org per user (provisioned at signup); the first
  # membership is that org. Returns {:error, _} (not a raise) so settle_pod/1
  # honors its spec and callers (e.g. the stop transition) can degrade safely.
  defp pod_wallet(%Pod{user_id: user_id}) do
    case org_for_user(user_id) do
      nil -> {:error, :no_org_for_user}
      # coveralls-ignore-next-line - defensive: DB read failure during wallet resolution
      {:error, _reason} = error -> error
      %Organization{} = org -> ensure_wallet(org)
    end
  end

  defp org_for_user(user_id) do
    query =
      Membership
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(user_id == ^user_id)
      |> Ash.Query.limit(1)

    with {:ok, [membership | _rest]} <- Ash.read(query, authorize?: false),
         {:ok, org} <- Organization.get_by_id(membership.organization_id, authorize?: false) do
      org
    else
      {:ok, []} -> nil
      # coveralls-ignore-next-line - defensive: DB read failure during org resolution
      {:error, _reason} = error -> error
    end
  end

  defp compute_hours(pod, period_start, period_end) do
    elapsed_seconds = DateTime.diff(period_end, period_start, :second)

    elapsed_hours =
      elapsed_seconds
      |> Decimal.new()
      |> Decimal.div(Decimal.new(3600))

    cpu_hours = Decimal.mult(pod.cpu_cores, elapsed_hours)

    ram_hours =
      pod.memory_mb
      |> Decimal.new()
      |> Decimal.div(Decimal.new(1024))
      |> Decimal.mult(elapsed_hours)

    storage_hours =
      pod.storage_gb
      |> Decimal.new()
      |> Decimal.mult(elapsed_hours)

    %{cpu_hours: cpu_hours, ram_hours: ram_hours, storage_hours: storage_hours}
  end

  defp compute_credits(hours) do
    rates = usage_rates()

    hours.cpu_hours
    |> Decimal.mult(Decimal.new(rates[:cpu]))
    |> Decimal.add(Decimal.mult(hours.ram_hours, Decimal.new(rates[:ram])))
    |> Decimal.add(Decimal.mult(hours.storage_hours, Decimal.new(rates[:storage])))
    |> Decimal.round(0, :ceiling)
    |> Decimal.to_integer()
  end

  defp usage_rates do
    # Required config — defaults live in config.exs (single source), overridden
    # per-env in runtime.exs. fetch_env!/1 fails loudly if it's ever unset,
    # rather than silently falling back to a duplicated default here.
    Application.fetch_env!(:flux_vale, :usage_rates)
  end
end
