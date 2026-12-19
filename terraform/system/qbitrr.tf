resource "vault_policy" "qbitrr" {
  name = "qbitrr"

  policy = <<-EOT
    path "authentik/data/qbitrr-oidc" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "qbitrr" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "qbitrr"
  bound_service_account_names      = ["openbao-secret-sync"]
  bound_service_account_namespaces = ["media"]
  audience                         = "vault"
  token_policies                   = [vault_policy.qbitrr.name]

  token_type    = "service"
  token_period  = 86400
  token_ttl     = 3600
  token_max_ttl = 14400
}
