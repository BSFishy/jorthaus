resource "vault_policy" "recyclarr" {
  name = "recyclarr"

  policy = <<-EOT
    path "authentik/data/recyclarr-oidc" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "recyclarr" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "recyclarr"
  bound_service_account_names      = ["recyclarr-secret-sync"]
  bound_service_account_namespaces = ["media"]
  audience                         = "vault"
  token_policies                   = [vault_policy.recyclarr.name]

  token_type    = "service"
  token_period  = 86400
  token_ttl     = 3600
  token_max_ttl = 14400
}
