terraform {
  required_version = ">= 1.6.0"

  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = "~> 2025.2.0"
    }
  }

  backend "s3" {
    key = "authentik/terraform.tfstate"
  }
}

provider "authentik" {
  url   = var.authentik_url
  token = var.authentik_token
}
