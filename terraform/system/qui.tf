resource "vault_policy" "qui" {
  name = "qui"

  policy = <<-EOT
    path "authentik/data/qui-oidc" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "qui" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "qui"
  bound_service_account_names      = ["openbao-secret-sync"]
  bound_service_account_namespaces = ["media"]
  audience                         = "vault"
  token_policies                   = [vault_policy.qui.name]

  token_type    = "service"
  token_period  = 86400
  token_ttl     = 3600
  token_max_ttl = 14400
}
