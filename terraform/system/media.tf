resource "vault_mount" "media" {
  path        = "media"
  type        = "kv"
  description = "Media application secrets"

  options = {
    version = "2"
  }
}

resource "vault_policy" "qbittorrent" {
  name = "qbittorrent"

  policy = <<-EOT
    path "media/data/pia" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "qbittorrent" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "qbittorrent"
  bound_service_account_names      = ["openbao-secret-sync"]
  bound_service_account_namespaces = ["media"]
  audience                         = "vault"
  token_policies                   = [vault_policy.qbittorrent.name]

  token_type    = "service"
  token_period  = 86400
  token_ttl     = 3600
  token_max_ttl = 14400
}
