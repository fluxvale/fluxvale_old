defmodule FluxVale.Infrastructure.DomainTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias Ash.Error.Invalid
  alias Ash.Error.Unknown
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
  alias FluxVale.Infrastructure.Pod

  setup_all do
    Mimic.copy(Client)
    :ok
  end

  setup do
    stub(Client, :kubeconfig, fn ->
      {:error, Error.connection_error("K8s client not running")}
    end)

    user = Ash.Seed.seed!(User, %{email: "domain-test@example.com"})

    cluster =
      Cluster.create!(
        %{
          name: "Domain Test Cluster",
          slug: "domain-test-cluster",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1:12345"
        },
        actor: user
      )

    pod =
      Pod.create!(
        %{
          name: "Domain Test Pod",
          cluster_id: cluster.id,
          image: "nginx:alpine",
          port: 80
        },
        actor: user
      )

    {:ok, user: user, cluster: cluster, pod: pod}
  end

  describe "create" do
    test "creates a domain with valid attributes", %{pod: pod, user: user} do
      domain =
        Domain.create!(
          %{
            name: "myapp.example.com",
            pod_id: pod.id
          },
          actor: user
        )

      assert domain.name == "myapp.example.com"
      assert domain.status == :pending
      assert domain.pod_id == pod.id
      assert domain.user_id == user.id
      assert is_nil(domain.certificate_secret_name)
      assert domain.id
      assert domain.inserted_at
    end

    test "defaults status to :pending", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "a.example.com", pod_id: pod.id}, actor: user)

      assert domain.status == :pending
    end

    test "validates name format", %{pod: pod, user: user} do
      assert_raise Invalid, ~r/must be a valid domain/, fn ->
        Domain.create!(%{name: "Has Spaces!", pod_id: pod.id}, actor: user)
      end
    end

    test "rejects names longer than 253 characters (RFC 1035)", %{pod: pod, user: user} do
      too_long = String.duplicate("a", 254)

      assert_raise Invalid, ~r/must be 253 characters or fewer/, fn ->
        Domain.create!(%{name: too_long, pod_id: pod.id}, actor: user)
      end
    end

    test "requires pod_id" do
      assert_raise Invalid, ~r/is required/, fn ->
        Domain.create!(%{name: "no-pod.example.com"},
          actor: Ash.Seed.seed!(User, %{email: "x@x.io"})
        )
      end
    end

    test "requires user_id when no actor is present (SetUserFromActor is a no-op)", %{
      pod: pod
    } do
      # With no actor, SetUserFromActor leaves user_id unset and the presence
      # validation rejects the record. authorize?: false bypasses the create
      # policy (actor_present) so this change/validations path is exercised.
      assert {:error, %Invalid{}} =
               Domain.create(%{name: "no-actor.example.com", pod_id: pod.id}, authorize?: false)
    end
  end

  describe "identities" do
    test "enforces one domain per pod (MVP limit)", %{pod: pod, user: user} do
      Domain.create!(%{name: "first.example.com", pod_id: pod.id}, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Domain.create!(%{name: "second.example.com", pod_id: pod.id},
          actor: user
        )
      end
    end

    test "allows the same name on a different pod", %{
      pod: first_pod,
      cluster: cluster,
      user: user
    } do
      Domain.create!(
        %{name: "shared.example.com", pod_id: first_pod.id},
        actor: user
      )

      other_pod =
        Pod.create!(
          %{
            name: "Other Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # The same domain name can be attached to a different pod.
      assert {:ok, _domain} =
               Domain.create(
                 %{name: "shared.example.com", pod_id: other_pod.id},
                 actor: user
               )
    end
  end

  describe "read" do
    test "get_by_id returns the domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "read.example.com", pod_id: pod.id}, actor: user)

      found = Domain.get_by_id!(domain.id, actor: user)
      assert found.id == domain.id
    end

    test "get_by_pod returns domains for that pod", %{pod: pod, user: user} do
      Domain.create!(%{name: "by-pod.example.com", pod_id: pod.id}, actor: user)

      results = Domain.get_by_pod!(pod.id, actor: user)
      assert Enum.any?(results, &(&1.pod_id == pod.id))
    end
  end

  describe "update" do
    test "updates certificate_secret_name and status_message (status is not accepted)", %{
      pod: pod,
      user: user
    } do
      domain =
        Domain.create!(%{name: "update.example.com", pod_id: pod.id},
          actor: user
        )

      updated =
        Domain.update!(
          domain,
          %{
            certificate_secret_name: "update-example-com-tls",
            status_message: "CNAME verified, cert requested"
          },
          actor: user
        )

      # status is intentionally not on the :update accept list — it moves only
      # via :verify (fluxvale-i2q.4 PR 2 Step 3). The default :pending sticks.
      assert updated.status == :pending
      assert updated.certificate_secret_name == "update-example-com-tls"
      assert updated.status_message == "CNAME verified, cert requested"
    end
  end

  describe "ownership policies" do
    test "only the owner can read a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "owned.example.com", pod_id: pod.id},
          actor: user
        )

      other = Ash.Seed.seed!(User, %{email: "other-user@example.com"})

      # Owner can read
      assert %Domain{} = Domain.get_by_id!(domain.id, actor: user)

      # Non-owner: Ash read policies filter the record out rather than forbidding,
      # so the get resolves to a not-found error.
      assert_raise Invalid, ~r/record not found/, fn ->
        Domain.get_by_id!(domain.id, actor: other)
      end
    end

    test "non-owner cannot update a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "no-touch.example.com", pod_id: pod.id},
          actor: user
        )

      other = Ash.Seed.seed!(User, %{email: "toucher@example.com"})

      assert_raise Ash.Error.Forbidden, fn ->
        Domain.update!(domain, %{status_message: "hax"}, actor: other)
      end
    end
  end

  describe "destroy" do
    test "deletes a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "destroy.example.com", pod_id: pod.id},
          actor: user
        )

      Domain.destroy!(domain, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Domain.get_by_id!(domain.id, actor: user)
      end
    end
  end

  describe "status state machine (Domain.StatusTransition)" do
    # The validation is wired into the :verify action in Step 3; these tests
    # drive it directly to lock the state-machine contract before the action
    # exists. An in-memory %Domain{} struct is enough — the validation only
    # reads changeset.data.status and get_attribute(:status), no persistence.
    alias FluxVale.Infrastructure.Domain.StatusTransition

    defp transition_result(old_status, new_status) do
      %Domain{status: old_status, name: "sm.test"}
      |> Ash.Changeset.for_update(:update, %{}, authorize?: false)
      |> Ash.Changeset.force_change_attribute(:status, new_status)
      |> StatusTransition.validate([], %{})
    end

    test "allows pending -> verified" do
      assert :ok == transition_result(:pending, :verified)
    end

    test "allows pending -> error" do
      assert :ok == transition_result(:pending, :error)
    end

    test "allows verified -> active" do
      assert :ok == transition_result(:verified, :active)
    end

    test "allows verified -> error" do
      assert :ok == transition_result(:verified, :error)
    end

    test "allows active -> error" do
      assert :ok == transition_result(:active, :error)
    end

    test "allows error -> pending (retry)" do
      assert :ok == transition_result(:error, :pending)
    end

    test "is a no-op when status is not changing (nil new status)" do
      assert :ok == transition_result(:pending, nil)
    end

    test "forbids skipping verify (pending -> active)" do
      assert {:error, _error} = transition_result(:pending, :active)
    end

    test "forbids pending -> running-equivalent (no such transition)" do
      assert {:error, _error} = transition_result(:active, :pending)
    end

    test "forbids verified -> pending (must go through error)" do
      assert {:error, _error} = transition_result(:verified, :pending)
    end

    test "init/1 returns empty opts" do
      assert {:ok, []} = StatusTransition.init([])
    end

    test "atomic?/0 is false (non-atomic validation)" do
      refute StatusTransition.atomic?()
    end

    test "describe/1 returns a state-machine message" do
      described = StatusTransition.describe([])

      assert [{:message, message}, {:vars, []}] = described
      assert message =~ "state machine"
    end
  end

  describe "global uniqueness of active domain names" do
    # A domain name resolves to one target, so it can only be live on one pod.
    # The :verify action (Step 3) checks this at the app layer; the partial
    # unique index (domains_name_active_unique) is the DB-level backstop. Two
    # pending rows with the same name must coexist; two verified/active rows
    # must not. The index is a raw DB constraint (not an Ash identity), so a
    # violation surfaces as Ecto.ConstraintError, not Ash.Error.Invalid.
    test "two pending domains with the same name coexist", %{pod: pod, user: user} do
      other_pod =
        Pod.create!(
          %{
            name: "Other Pod For Uniqueness",
            cluster_id: pod.cluster_id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      Ash.Seed.seed!(Domain, %{
        name: "dupe.example.com",
        status: :pending,
        pod_id: pod.id,
        user_id: user.id
      })

      # Same name, different pod, both pending — allowed.
      Ash.Seed.seed!(Domain, %{
        name: "dupe.example.com",
        status: :pending,
        pod_id: other_pod.id,
        user_id: user.id
      })
    end

    test "two active domains with the same name are rejected by the DB index", %{
      pod: pod,
      user: user
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Other Pod For Active Dupe",
            cluster_id: pod.cluster_id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      Ash.Seed.seed!(Domain, %{
        name: "live.example.com",
        status: :active,
        pod_id: pod.id,
        user_id: user.id
      })

      # Same name, different pod, both active — DB partial unique index rejects.
      # AshPostgres wraps the unknown constraint (not an Ash identity) as
      # Ash.Error.Unknown; the raw constraint name appears in the message.
      assert_raise Unknown, ~r/domains_name_active_unique/, fn ->
        Ash.Seed.seed!(Domain, %{
          name: "live.example.com",
          status: :active,
          pod_id: other_pod.id,
          user_id: user.id
        })
      end
    end

    test "verified and active with the same name are rejected (both live states)", %{
      pod: pod,
      user: user
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Other Pod For Mixed Dupe",
            cluster_id: pod.cluster_id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      Ash.Seed.seed!(Domain, %{
        name: "mixed.example.com",
        status: :verified,
        pod_id: pod.id,
        user_id: user.id
      })

      assert_raise Unknown, ~r/domains_name_active_unique/, fn ->
        Ash.Seed.seed!(Domain, %{
          name: "mixed.example.com",
          status: :active,
          pod_id: other_pod.id,
          user_id: user.id
        })
      end
    end
  end
end
