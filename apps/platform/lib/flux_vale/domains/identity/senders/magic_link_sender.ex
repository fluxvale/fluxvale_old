defmodule FluxVale.Identity.Senders.MagicLinkSender do
  @moduledoc """
  Sends magic link emails for passwordless authentication.

  In development, emails are sent via Swoosh and can be viewed at `/dev/mailbox`.
  In production, configure a proper mailer adapter (Mailgun, SendGrid, etc.).
  """
  use AshAuthentication.Sender

  alias FluxVale.Mailer

  @impl AshAuthentication.Sender
  def send(user_or_email, token, _opts) do
    # user_or_email is either a User struct (existing user) or an email string (new user)
    email_address = get_email(user_or_email)

    # Build the magic link URL
    magic_url = build_magic_url(token)

    # Build and send email via Swoosh
    # In development, view emails at http://localhost:4000/dev/mailbox
    email =
      Swoosh.Email.new()
      |> Swoosh.Email.to(email_address)
      |> Swoosh.Email.from({"FluxVale", "noreply@fluxvale.com"})
      |> Swoosh.Email.subject("Sign in to FluxVale")
      |> Swoosh.Email.html_body(html_body(magic_url))
      |> Swoosh.Email.text_body(text_body(magic_url))

    case Mailer.deliver(email) do
      {:ok, _result} ->
        :ok

      {:error, reason} ->
        require Logger

        Logger.error("Failed to send magic link email: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Extract email address from user struct or use the string directly
  defp get_email(%{email: email}), do: to_string(email)
  defp get_email(email) when is_binary(email), do: email

  # Build the magic link URL with the token
  # The frontend will handle this route and extract the token
  defp build_magic_url(token) do
    base_url = Application.get_env(:flux_vale, :web_url, "http://localhost:3000")
    "#{base_url}/auth/verify?token=#{URI.encode_www_form(token)}"
  end

  # HTML email body
  defp html_body(url) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Sign in to FluxVale</title>
    </head>
    <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; max-width: 600px; margin: 0 auto; padding: 20px;">
      <div style="background: #f9fafb; border-radius: 8px; padding: 32px; margin: 20px 0;">
        <h1 style="margin-top: 0; color: #111827;">Sign in to FluxVale</h1>

        <p>Click the button below to sign in. This link will expire in <strong>15 minutes</strong>.</p>

        <div style="margin: 32px 0;">
          <a href="#{url}" style="display: inline-block; background: #4f46e5; color: white; text-decoration: none; padding: 12px 24px; border-radius: 6px; font-weight: 500;">
            Sign in to FluxVale
          </a>
        </div>

        <p style="color: #6b7280; font-size: 14px;">
          Or copy and paste this URL into your browser:<br>
          <code style="background: #e5e7eb; padding: 4px 8px; border-radius: 4px; word-break: break-all;">#{url}</code>
        </p>

        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 32px 0;">

        <p style="color: #6b7280; font-size: 14px; margin-bottom: 0;">
          If you didn't request this email, you can safely ignore it. This magic link will expire in 15 minutes and can only be used once.
        </p>
      </div>
    </body>
    </html>
    """
  end

  # Plain text email body (fallback)
  defp text_body(url) do
    """
    Sign in to FluxVale
    ===================

    Click the link below to sign in:

    #{url}

    This link will expire in 15 minutes and can only be used once.

    If you didn't request this email, you can safely ignore it.

    ---
    FluxVale
    """
  end
end
