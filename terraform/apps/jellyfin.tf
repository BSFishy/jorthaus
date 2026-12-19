resource "authentik_property_mapping_provider_scope" "jellyfin_profile" {
  name        = "Jellyfin profile"
  scope_name  = "profile"
  description = "Provides the Jellyfin display name and username."
  expression  = <<-EOT
    return delete_none_values({
        "name": request.user.name,
        "preferred_username": request.user.username,
    })
  EOT
}

resource "authentik_property_mapping_provider_scope" "jellyfin_email" {
  name        = "Jellyfin email"
  scope_name  = "email"
  description = "Provides the Jellyfin account email address."
  expression  = <<-EOT
    return delete_none_values({
        "email": request.user.email,
    })
  EOT
}

resource "authentik_property_mapping_provider_scope" "jellyfin_groups" {
  name        = "Jellyfin groups"
  scope_name  = "groups"
  description = "Provides the Jellyfin access and administrator groups."
  expression  = <<-EOT
    return {
        "groups": [
            group.name for group in request.user.groups.all()
            if group.name in ["jorthaus-admins", "jorthaus-friends"]
        ],
    }
  EOT
}

resource "authentik_provider_oauth2" "jellyfin" {
  name                       = "Jellyfin"
  client_id                  = "jellyfin"
  client_type                = "confidential"
  authorization_flow         = data.authentik_flow.provider_authorization.id
  invalidation_flow          = data.authentik_flow.provider_invalidation.id
  issuer_mode                = "per_provider"
  signing_key                = data.authentik_certificate_key_pair.generated.id
  sub_mode                   = "user_uuid"
  grant_types                = ["authorization_code", "refresh_token"]
  include_claims_in_id_token = true
  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    authentik_property_mapping_provider_scope.jellyfin_profile.id,
    authentik_property_mapping_provider_scope.jellyfin_email.id,
    authentik_property_mapping_provider_scope.jellyfin_groups.id,
  ]

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://jellyfin.jort.haus/sso/OIDC/Callback/authentik"
    },
  ]
}

resource "authentik_application" "jellyfin" {
  name              = "Jellyfin"
  slug              = "jellyfin"
  protocol_provider = authentik_provider_oauth2.jellyfin.id
}

resource "authentik_policy_binding" "jellyfin_friends" {
  target = authentik_application.jellyfin.uuid
  group  = authentik_group.jorthaus_friends.id
  order  = 0
}

resource "authentik_policy_binding" "jellyfin_admins" {
  target = authentik_application.jellyfin.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 1
}

resource "vault_kv_secret_v2" "jellyfin_oidc" {
  mount = "authentik"
  name  = "jellyfin-oidc"

  data_json_wo = jsonencode({
    client_id       = authentik_provider_oauth2.jellyfin.client_id
    client_secret   = authentik_provider_oauth2.jellyfin.client_secret
    issuer_url      = "https://auth.jort.haus/application/o/jellyfin/"
    redirect_uri    = "https://jellyfin.jort.haus/sso/OIDC/Callback/authentik"
    provider_id     = "authentik"
    scopes          = "openid profile email groups"
    username_claim  = "preferred_username"
    display_claim   = "name"
    email_claim     = "email"
    role_claim_path = "groups"
  })
  data_json_wo_version = 1
}
