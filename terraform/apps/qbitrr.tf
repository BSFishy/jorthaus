resource "authentik_property_mapping_provider_scope" "qbitrr_profile" {
  name        = "qBitrr profile"
  scope_name  = "profile"
  description = "Provides the qBitrr display name and username."
  expression  = <<-EOT
    return delete_none_values({
        "name": request.user.name,
        "preferred_username": request.user.username,
    })
  EOT
}

resource "authentik_property_mapping_provider_scope" "qbitrr_email" {
  name        = "qBitrr email"
  scope_name  = "email"
  description = "Provides the qBitrr account email address."
  expression  = <<-EOT
    return delete_none_values({
        "email": request.user.email,
    })
  EOT
}

resource "authentik_provider_oauth2" "qbitrr" {
  name               = "qBitrr"
  client_id          = "qbitrr"
  client_type        = "confidential"
  authorization_flow = data.authentik_flow.provider_authorization.id
  invalidation_flow  = data.authentik_flow.provider_invalidation.id
  issuer_mode        = "per_provider"
  signing_key        = data.authentik_certificate_key_pair.generated.id
  sub_mode           = "user_uuid"
  grant_types        = ["authorization_code", "refresh_token"]
  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    authentik_property_mapping_provider_scope.qbitrr_profile.id,
    authentik_property_mapping_provider_scope.qbitrr_email.id,
  ]

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://qbitrr.jort.haus/signin-oidc"
    },
  ]
}

resource "authentik_application" "qbitrr" {
  name              = "qBitrr"
  slug              = "qbitrr"
  protocol_provider = authentik_provider_oauth2.qbitrr.id
}

resource "authentik_policy_binding" "qbitrr_admins" {
  target = authentik_application.qbitrr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "vault_kv_secret_v2" "qbitrr_oidc" {
  mount = "authentik"
  name  = "qbitrr-oidc"

  data_json_wo = jsonencode({
    client_id     = authentik_provider_oauth2.qbitrr.client_id
    client_secret = authentik_provider_oauth2.qbitrr.client_secret
  })
  data_json_wo_version = 1
}
