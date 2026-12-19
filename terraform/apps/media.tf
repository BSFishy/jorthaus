resource "authentik_provider_proxy" "sonarr" {
  name                  = "Sonarr"
  external_host         = "https://sonarr.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "sonarr" {
  name              = "Sonarr"
  slug              = "sonarr"
  protocol_provider = authentik_provider_proxy.sonarr.id
}

resource "authentik_policy_binding" "sonarr_admins" {
  target = authentik_application.sonarr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "radarr" {
  name                  = "Radarr"
  external_host         = "https://radarr.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "radarr" {
  name              = "Radarr"
  slug              = "radarr"
  protocol_provider = authentik_provider_proxy.radarr.id
}

resource "authentik_policy_binding" "radarr_admins" {
  target = authentik_application.radarr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "sonarr_4k" {
  name                  = "Sonarr 4K"
  external_host         = "https://sonarr-4k.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "sonarr_4k" {
  name              = "Sonarr 4K"
  slug              = "sonarr-4k"
  protocol_provider = authentik_provider_proxy.sonarr_4k.id
}

resource "authentik_policy_binding" "sonarr_4k_admins" {
  target = authentik_application.sonarr_4k.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "radarr_4k" {
  name                  = "Radarr 4K"
  external_host         = "https://radarr-4k.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "radarr_4k" {
  name              = "Radarr 4K"
  slug              = "radarr-4k"
  protocol_provider = authentik_provider_proxy.radarr_4k.id
}

resource "authentik_policy_binding" "radarr_4k_admins" {
  target = authentik_application.radarr_4k.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "prowlarr" {
  name                  = "Prowlarr"
  external_host         = "https://prowlarr.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "prowlarr" {
  name              = "Prowlarr"
  slug              = "prowlarr"
  protocol_provider = authentik_provider_proxy.prowlarr.id
}

resource "authentik_policy_binding" "prowlarr_admins" {
  target = authentik_application.prowlarr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "qbittorrent" {
  name                  = "qBittorrent"
  external_host         = "https://torrent.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "qbittorrent" {
  name              = "qBittorrent"
  slug              = "qbittorrent"
  protocol_provider = authentik_provider_proxy.qbittorrent.id
}

resource "authentik_policy_binding" "qbittorrent_admins" {
  target = authentik_application.qbittorrent.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "bazarr" {
  name                  = "Bazarr"
  external_host         = "https://bazarr.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "bazarr" {
  name              = "Bazarr"
  slug              = "bazarr"
  protocol_provider = authentik_provider_proxy.bazarr.id
}

resource "authentik_policy_binding" "bazarr_admins" {
  target = authentik_application.bazarr.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}

resource "authentik_provider_proxy" "bazarr_4k" {
  name                  = "Bazarr 4K"
  external_host         = "https://bazarr-4k.jort.haus"
  mode                  = "forward_single"
  access_token_validity = "hours=8"
  authorization_flow    = data.authentik_flow.provider_authorization.id
  invalidation_flow     = data.authentik_flow.provider_invalidation.id
}

resource "authentik_application" "bazarr_4k" {
  name              = "Bazarr 4K"
  slug              = "bazarr-4k"
  protocol_provider = authentik_provider_proxy.bazarr_4k.id
}

resource "authentik_policy_binding" "bazarr_4k_admins" {
  target = authentik_application.bazarr_4k.uuid
  group  = data.authentik_group.jorthaus_admins.id
  order  = 0
}
