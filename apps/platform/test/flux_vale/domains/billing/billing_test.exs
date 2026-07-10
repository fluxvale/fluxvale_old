defmodule FluxVale.BillingTest do
  @moduledoc """
  Unit tests for the `FluxVale.Billing` domain — wallet provisioning,
  idempotent ledger posting, balance computation, and authorization policies
  (fluxvale-bzf.1).
  """
  use FluxVale.DataCase, async: true

  alias Ash.Error.Forbidden
  alias Ash.Error.Invalid
  alias FluxVale.Accounts
  alias FluxVale.Billing
  alias FluxVale.Billing.CreditTransaction

  describe "ensure_wallet/1" do
    test "creates a wallet for an organization that has none" do
      org = personal_org(build_user())

      assert {:ok, wallet} = Billing.ensure_wallet(org)
      assert wallet.organization_id == org.id
    end

    test "is idempotent: a second call returns the same wallet" do
      org = personal_org(build_user())

      assert {:ok, first} = Billing.ensure_wallet(org)
      assert {:ok, second} = Billing.ensure_wallet(org)
      assert first.id == second.id
    end

    test "ensure_wallet!/1 returns the wallet directly" do
      org = personal_org(build_user())
      org_id = org.id

      assert %Billing.Wallet{organization_id: ^org_id} = Billing.ensure_wallet!(org)
    end

    test "ensures one wallet per organization (unique_org identity)" do
      org = personal_org(build_user())

      assert {:ok, _wallet} = Billing.ensure_wallet(org)

      assert {:error, %Invalid{}} =
               Billing.Wallet
               |> Ash.Changeset.for_create(:create, %{organization_id: org.id})
               |> Ash.create(authorize?: false)
    end
  end

  describe "post/5 and balance/1" do
    test "a credit increases the balance" do
      wallet = wallet_for(build_user())

      assert {:ok, _txn} = Billing.post(wallet, :credit, 500, :welcome)
      assert Billing.balance(wallet) == 500
    end

    test "an uncredit decreases the balance" do
      wallet = wallet_for(build_user())
      Billing.post(wallet, :credit, 500, :welcome)

      assert {:ok, _txn} = Billing.post(wallet, :uncredit, 200, :usage)
      assert Billing.balance(wallet) == 300
    end

    test "the sign is derived from type, not the magnitude input" do
      wallet = wallet_for(build_user())

      # A negative magnitude passed to :credit still credits positively.
      assert {:ok, _txn} = Billing.post(wallet, :credit, -100, :welcome)
      assert Billing.balance(wallet) == 100

      # A negative magnitude passed to :uncredit still subtracts.
      assert {:ok, _txn} = Billing.post(wallet, :uncredit, -40, :usage)
      assert Billing.balance(wallet) == 60
    end

    test "a wallet with no transactions has a balance of 0" do
      wallet = wallet_for(build_user())
      assert Billing.balance(wallet) == 0
    end

    test "a mixed ledger computes the balance correctly" do
      wallet = wallet_for(build_user())

      Billing.post(wallet, :credit, 1_000, :welcome)
      Billing.post(wallet, :credit, 500, :purchase)
      Billing.post(wallet, :uncredit, 300, :usage)
      Billing.post(wallet, :uncredit, 150, :usage)
      Billing.post(wallet, :credit, 50, :refund)

      assert Billing.balance(wallet) == 1_100
    end

    test "records an immutable ledger entry with the signed amount and type" do
      wallet = wallet_for(build_user())

      assert {:ok, txn} = Billing.post(wallet, :uncredit, 250, :usage)
      assert txn.amount == -250
      assert txn.type == :uncredit
      assert txn.reason == :usage
      assert txn.wallet_id == wallet.id
    end
  end

  describe "post/5 idempotency" do
    test "a repeated idempotency key returns the existing transaction" do
      wallet = wallet_for(build_user())

      assert {:ok, first} =
               Billing.post(wallet, :credit, 100, :purchase, idempotency_key: "dodo-tx-1")

      assert {:ok, second} =
               Billing.post(wallet, :credit, 100, :purchase, idempotency_key: "dodo-tx-1")

      assert first.id == second.id
      assert Billing.balance(wallet) == 100
    end

    test "different idempotency keys both post" do
      wallet = wallet_for(build_user())

      assert {:ok, _txn} = Billing.post(wallet, :credit, 100, :purchase, idempotency_key: "tx-a")
      assert {:ok, _txn} = Billing.post(wallet, :credit, 100, :purchase, idempotency_key: "tx-b")

      assert Billing.balance(wallet) == 200
    end

    test "a posting without a key always inserts" do
      wallet = wallet_for(build_user())

      assert {:ok, _txn} = Billing.post(wallet, :credit, 100, :welcome)
      assert {:ok, _txn} = Billing.post(wallet, :credit, 100, :welcome)

      assert Billing.balance(wallet) == 200
    end
  end

  describe "SignMatchesType validation (defense-in-depth)" do
    alias FluxVale.Billing.Validations.SignMatchesType

    test "reports as non-atomic and exposes its validation message" do
      refute SignMatchesType.atomic?()
      assert [message: message, vars: _vars] = SignMatchesType.describe([])
      assert message =~ "amount sign must match type"
    end

    test "rejects a :credit with a non-positive amount" do
      wallet = wallet_for(build_user())

      assert {:error, %Invalid{errors: errors}} =
               CreditTransaction
               |> Ash.Changeset.for_create(:create, %{
                 wallet_id: wallet.id,
                 amount: -50,
                 type: :credit,
                 reason: :welcome
               })
               |> Ash.create(authorize?: false)

      assert Enum.any?(errors, &sign_mismatch?/1)
    end

    test "rejects an :uncredit with a non-negative amount" do
      wallet = wallet_for(build_user())

      assert {:error, %Invalid{errors: errors}} =
               CreditTransaction
               |> Ash.Changeset.for_create(:create, %{
                 wallet_id: wallet.id,
                 amount: 50,
                 type: :uncredit,
                 reason: :usage
               })
               |> Ash.create(authorize?: false)

      assert Enum.any?(errors, &sign_mismatch?/1)
    end
  end

  describe "database-level sign guardrail" do
    test "the CHECK constraint rejects a mismatched sign written via direct SQL" do
      wallet = wallet_for(build_user())
      wallet_id = Ecto.UUID.dump!(wallet.id)
      now = DateTime.utc_now(:microsecond)

      # type='credit' with a negative amount violates the constraint, even when
      # the row is written outside Ash (defense-in-depth for the ledger).
      assert_raise Postgrex.Error, ~r/amount_sign_matches_type/, fn ->
        Repo.insert_all("billing_credit_transactions", [
          %{
            wallet_id: wallet_id,
            amount: -50,
            type: "credit",
            reason: "welcome",
            inserted_at: now,
            updated_at: now
          }
        ])
      end
    end
  end

  describe "grant_welcome_credits/1" do
    test "credits the wallet with the configured amount" do
      org = personal_org(build_user())

      amount = Application.get_env(:flux_vale, :welcome_credit_amount, 1000)

      assert {:ok, txn} = Billing.grant_welcome_credits(org)
      assert txn.type == :credit
      assert txn.reason == :welcome
      assert txn.amount == amount

      wallet = Billing.ensure_wallet!(org)
      assert Billing.balance(wallet) == amount
    end

    test "is idempotent only at the caller level (no idempotency key)" do
      org = personal_org(build_user())
      amount = Application.get_env(:flux_vale, :welcome_credit_amount, 1000)

      # Calling twice posts two transactions — the caller must enforce
      # idempotency via the `created?` flag from provision_personal_org.
      Billing.grant_welcome_credits(org)
      Billing.grant_welcome_credits(org)

      wallet = Billing.ensure_wallet!(org)
      assert Billing.balance(wallet) == amount * 2
    end
  end

  describe "authorization policies" do
    test "a member can read their own organization's wallet" do
      user = build_user()
      org = personal_org(user)
      {:ok, wallet} = Billing.ensure_wallet(org)

      assert {:ok, [read_wallet]} =
               Billing.Wallet
               |> Ash.Query.for_read(:read, %{}, actor: user)
               |> Ash.read()

      assert read_wallet.id == wallet.id
    end

    test "a non-member cannot read the wallet" do
      owner = build_user()
      org = personal_org(owner)
      {:ok, _wallet} = Billing.ensure_wallet(org)

      other = build_user()

      assert {:ok, []} =
               Billing.Wallet
               |> Ash.Query.for_read(:read, %{}, actor: other)
               |> Ash.read()
    end

    test "a member cannot post credits (system operation only)" do
      user = build_user()
      wallet = wallet_for(user)

      assert {:error, %Forbidden{}} =
               CreditTransaction
               |> Ash.Changeset.for_create(
                 :create,
                 %{wallet_id: wallet.id, amount: 50, type: :credit, reason: :welcome},
                 actor: user
               )
               |> Ash.create()
    end

    test "a member cannot create a wallet (system operation only)" do
      user = build_user()
      org = personal_org(user)

      assert {:error, %Forbidden{}} =
               Billing.Wallet
               |> Ash.Changeset.for_create(:create, %{organization_id: org.id}, actor: user)
               |> Ash.create()
    end
  end

  # Helpers

  defp personal_org(user) do
    {:ok, org, _created?} = Accounts.provision_personal_org(user)
    org
  end

  defp wallet_for(user) do
    org = personal_org(user)
    {:ok, wallet} = Billing.ensure_wallet(org)
    wallet
  end

  defp sign_mismatch?(%{message: message}) when is_binary(message) do
    String.contains?(message, "sign must match type")
  end

  defp sign_mismatch?(%Ash.Error.Changes.InvalidAttribute{message: message}) do
    is_binary(message) and String.contains?(message, "sign must match type")
  end

  defp sign_mismatch?(_other), do: false
end
