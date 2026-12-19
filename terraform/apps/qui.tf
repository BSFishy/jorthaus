resource "authentik_property_mapping_provider_scope" "qui_profile" {
  name        = "Qui profile"
  scope_name  = "profile"
  description = "Provides the Qui display name and username."
  expression  = <<-EOT
    return delete_none_values({
        "name": request.user.name,
        "preferred_username": request.user.username,
    })
  EOT
}

resource "authentik_property_mapping_provider_scope" "qui_email" {
  name        = "Qui email"
  scope_name  = "email"
  description = "Provides the Qui account email address."
  expression  = <<-EOT
    return delete_none_values({
        "email": request.user.email,
    })
  EOT
}

resource "authentik_provider_oauth2" "qui" {
  name               = "Qui"
  client_id          = "qui"
  client_type        = "confidential"
  authorization_flow = data.authentik_flow.provider_authorization.id
  invalidation_flow  = data.authentik_flow.provider_invalidation.id
  issuer_mode        = "per_provider"
  signing_key        = data.authentik_certificate_key_pair.generated.id
  sub_mode           = "user_uuid"
  grant_types        = ["authorization_code", "refresh_token"]
  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    authentik_property_mapping_provider_scope.qui_profile.id,
    authentik_property_mapping_provider_scope.qui_email.id,
  ]

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://qui.jort.haus/api/auth/oidc/callback"
    },
  ]
}

resource "authentik_application" "qui" {
  name              = "Qui"
  slug              = "qui"
  protocol_provider = authentik_provider_oauth2.qui.id
}

resource "authentik_policy_binding" "qui_admins" {
  target = authentik_application.qui.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "vault_kv_secret_v2" "qui_oidc" {
  mount = "authentik"
  name  = "qui-oidc"

  data_json_wo = jsonencode({
    client_id     = authentik_provider_oauth2.qui.client_id
    client_secret = authentik_provider_oauth2.qui.client_secret
  })
  data_json_wo_version = 1
}
