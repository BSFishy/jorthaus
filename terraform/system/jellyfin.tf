resource "vault_policy" "jellyfin" {
  name = "jellyfin"

  policy = <<-EOT
    path "authentik/data/jellyfin-oidc" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "jellyfin" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "jellyfin"
  bound_service_account_names      = ["openbao-secret-sync"]
  bound_service_account_namespaces = ["media"]
  audience                         = "vault"
  token_policies                   = [vault_policy.jellyfin.name]

  token_type    = "service"
  token_period  = 86400
  token_ttl     = 3600
  token_max_ttl = 14400
}
