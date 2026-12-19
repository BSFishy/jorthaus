resource "authentik_provider_proxy" "magnetissimo" {
  name                  = "Magnetissimo"
  external_host         = "https://magnetissimo.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "magnetissimo" {
  name              = "Magnetissimo"
  slug              = "magnetissimo"
  protocol_provider = authentik_provider_proxy.magnetissimo.id
}

resource "authentik_policy_binding" "magnetissimo_admins" {
  target = authentik_application.magnetissimo.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}
