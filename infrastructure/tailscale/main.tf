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

variable "settings" {
  type = object({
    acls_externally_managed_on                  = optional(bool)
    acls_external_link                          = optional(string)
    devices_approval_on                         = optional(bool)
    devices_auto_updates_on                     = optional(bool)
    devices_key_duration_days                   = optional(number)
    users_approval_on                           = optional(bool)
    users_role_allowed_to_join_external_tailnet = optional(string)
    network_flow_logging_on                     = optional(bool)
    posture_identity_collection_on              = optional(bool)
    https_enabled                               = optional(bool)
    route_selection                             = optional(string)
  })
}

variable "dns" {
  type = object({
    magic_dns          = bool
    override_local_dns = bool
    search_paths       = list(string)
    nameservers = list(object({
      address            = string
      use_with_exit_node = bool
    }))
    split_dns = list(object({
      domain = string
      nameservers = list(object({
        address            = string
        use_with_exit_node = bool
      }))
    }))
  })
}

variable "servers" {
  type = map(object({
    node_id             = string
    tags                = set(string)
    key_expiry_disabled = bool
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

resource "tailscale_tailnet_settings" "tailnet" {
  acls_externally_managed_on                  = var.settings.acls_externally_managed_on
  acls_external_link                          = var.settings.acls_external_link
  devices_approval_on                         = var.settings.devices_approval_on
  devices_auto_updates_on                     = var.settings.devices_auto_updates_on
  devices_key_duration_days                   = var.settings.devices_key_duration_days
  users_approval_on                           = var.settings.users_approval_on
  users_role_allowed_to_join_external_tailnet = var.settings.users_role_allowed_to_join_external_tailnet
  network_flow_logging_on                     = var.settings.network_flow_logging_on
  posture_identity_collection_on              = var.settings.posture_identity_collection_on
  https_enabled                               = var.settings.https_enabled
  route_selection                             = var.settings.route_selection

  lifecycle {
    prevent_destroy = true
  }
}

resource "tailscale_dns_configuration" "tailnet" {
  magic_dns          = var.dns.magic_dns
  override_local_dns = var.dns.override_local_dns
  search_paths       = var.dns.search_paths

  dynamic "nameservers" {
    for_each = var.dns.nameservers
    content {
      address            = nameservers.value.address
      use_with_exit_node = nameservers.value.use_with_exit_node
    }
  }

  dynamic "split_dns" {
    for_each = var.dns.split_dns
    content {
      domain = split_dns.value.domain
      dynamic "nameservers" {
        for_each = split_dns.value.nameservers
        content {
          address            = nameservers.value.address
          use_with_exit_node = nameservers.value.use_with_exit_node
        }
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Destroying this resource turns key expiry back on for a running server.
resource "tailscale_device_key" "server" {
  for_each            = var.servers
  device_id           = each.value.node_id
  key_expiry_disabled = each.value.key_expiry_disabled

  lifecycle {
    prevent_destroy = true
  }
}

resource "tailscale_device_tags" "server" {
  for_each  = var.servers
  device_id = each.value.node_id
  tags      = each.value.tags

  lifecycle {
    prevent_destroy = true
  }
}
