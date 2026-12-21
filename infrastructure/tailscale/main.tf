terraform {
  required_version = ">= 1.10.0"
  backend "local" {}
  required_providers {
    tailscale = {
      source  = "tailscale/tailscale"
      version = "0.30.0"
    }
  }
}

provider "tailscale" {
  base_url = "https://api.tailscale.com"
  tailnet  = var.tailnet
}

variable "tailnet" {
  type      = string
  sensitive = true
}

variable "policy" {
  type = string
}

variable "services" {
  type = map(object({
    tags    = optional(set(string), [])
    comment = optional(string, "")
  }))
}

resource "tailscale_service" "https" {
  for_each = var.services
  name     = each.key
  ports    = ["tcp:443"]
  tags     = each.value.tags
  comment  = each.value.comment

  lifecycle {
    prevent_destroy = true
  }
}

resource "tailscale_acl" "policy" {
  acl = var.policy

  lifecycle {
    prevent_destroy = true
  }
}
