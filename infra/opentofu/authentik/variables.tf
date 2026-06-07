variable "authentik_url" {
  description = "Authentik instance URL"
  type        = string
  default     = "https://id.fluxvale.com"
}

variable "authentik_token" {
  description = "Authentik API token (from BWS)"
  type        = string
  sensitive   = true
}

variable "postmark_api_key_staging" {
  description = "Postmark API key for staging (from BWS)"
  type        = string
  sensitive   = true
}

variable "postmark_sender_email_staging" {
  description = "Postmark sender email for staging (from BWS)"
  type        = string
}

variable "postmark_api_key_production" {
  description = "Postmark API key for production (from BWS)"
  type        = string
  sensitive   = true
}

variable "postmark_sender_email_production" {
  description = "Postmark sender email for production (from BWS)"
  type        = string
}
