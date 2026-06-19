variable "authentik_url" {
  description = "Authentik instance URL"
  type        = string
  default     = "https://id.fluxvale.com"
}

# Branding (fluxvale-0vj.10)
variable "authentik_brand_domain" {
  description = "Hostname this FluxVale brand applies to (must match the Authentik ingress host)"
  type        = string
  default     = "id.fluxvale.com"
}

variable "authentik_brand_logo_url" {
  description = "Public URL of the FluxVale mark used for the brand logo + favicon"
  type        = string
  default     = "https://www.fluxvale.com/favicon.svg"
}

variable "authentik_flow_background_url" {
  description = "Public URL of the FluxVale-branded flow background image"
  type        = string
  default     = "https://www.fluxvale.com/flow-background.svg"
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
