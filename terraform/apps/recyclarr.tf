resource "authentik_property_mapping_provider_scope" "recyclarr_profile" {
  name        = "Recyclarr profile"
  scope_name  = "profile"
  description = "Provides the Recyclarr display name and username."
  expression  = <<-EOT
    return delete_none_values({
        "name": request.user.name,
        "preferred_username": request.user.username,
    })
  EOT
}

resource "authentik_property_mapping_provider_scope" "recyclarr_email" {
  name        = "Recyclarr email"
  scope_name  = "email"
  description = "Provides the Recyclarr account email address."
  expression  = <<-EOT
    return delete_none_values({
        "email": request.user.email,
    })
  EOT
}

resource "authentik_provider_oauth2" "recyclarr" {
  name               = "Recyclarr"
  client_id          = "recyclarr"
  client_type        = "confidential"
  authorization_flow = data.authentik_flow.provider_authorization.id
  invalidation_flow  = data.authentik_flow.provider_invalidation.id
  issuer_mode        = "per_provider"
  signing_key        = data.authentik_certificate_key_pair.generated.id
  sub_mode           = "user_uuid"
  grant_types        = ["authorization_code", "refresh_token"]
  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    authentik_property_mapping_provider_scope.recyclarr_profile.id,
    authentik_property_mapping_provider_scope.recyclarr_email.id,
  ]

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://recyclarr.jort.haus/api/v1/auth/oidc/callback"
    },
  ]
}

resource "authentik_application" "recyclarr" {
  name              = "Recyclarr"
  slug              = "recyclarr"
  protocol_provider = authentik_provider_oauth2.recyclarr.id
}

resource "authentik_policy_binding" "recyclarr_admins" {
  target = authentik_application.recyclarr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "vault_kv_secret_v2" "recyclarr_oidc" {
  mount = "authentik"
  name  = "recyclarr-oidc"

  data_json_wo = jsonencode({
    client_id     = authentik_provider_oauth2.recyclarr.client_id
    client_secret = authentik_provider_oauth2.recyclarr.client_secret
  })
  data_json_wo_version = 1
}
