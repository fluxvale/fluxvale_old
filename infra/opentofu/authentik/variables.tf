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
