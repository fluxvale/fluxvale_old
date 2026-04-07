defmodule FluxVale.Identity.Senders.MagicLinkSenderTest do
  @moduledoc """
  Tests for the MagicLinkSender module.
  """
  use FluxVale.DataCase, async: true

  import ExUnit.CaptureLog
  import Mimic
  import Swoosh.TestAssertions

  alias FluxVale.Identity.Senders.MagicLinkSender

  setup :verify_on_exit!

  describe "send/3" do
    test "sends magic link email successfully" do
      user = %{email: "test@example.com"}
      token = "test-token-123"

      assert :ok == MagicLinkSender.send(user, token, [])

      # Verify email was sent
      assert_email_sent(fn email ->
        assert email.to == [{"", "test@example.com"}]
        assert email.from == {"FluxVale", "noreply@fluxvale.com"}
        assert email.subject == "Sign in to FluxVale"

        # Check that both HTML and text bodies contain the magic link
        assert email.html_body =~ "Sign in to FluxVale"
        assert email.html_body =~ "test-token-123"
        assert email.text_body =~ "Sign in to FluxVale"
        assert email.text_body =~ "test-token-123"
      end)
    end

    test "sends email with correct URL format" do
      user = %{email: "user@fluxvale.com"}
      token = "encoded-token-value"

      :ok = MagicLinkSender.send(user, token, [])

      assert_email_sent(fn email ->
        # URL should contain the token
        assert email.html_body =~ "/auth/verify?token="
        assert email.text_body =~ "/auth/verify?token="
      end)
    end

    test "returns error and logs when email delivery fails" do
      user = %{email: "test@example.com"}
      token = "test-token"
      error_reason = %{code: :smtp_error, message: "Connection refused"}

      # Mock the Mailer to return an error
      expect(FluxVale.Mailer, :deliver, fn _email ->
        {:error, error_reason}
      end)

      log =
        capture_log(fn ->
          result = MagicLinkSender.send(user, token, [])
          assert {:error, ^error_reason} = result
        end)

      # Verify that error was logged
      assert log =~ "Failed to send magic link email"
      assert log =~ "smtp_error"
    end
  end
end
