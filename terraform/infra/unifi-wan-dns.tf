resource "unifi_wan" "internet_1" {
  name = "Internet 1"
  site = var.site

  dns = {
    preference = "manual"
    primary    = "10.1.11.18"
    ipv6 = {
      preference = "manual"
      primary    = "fdc8:5898:60c2:0001::53"
    }
  }
}

import {
  to = unifi_wan.internet_1
  id = "Internet 1"
}
