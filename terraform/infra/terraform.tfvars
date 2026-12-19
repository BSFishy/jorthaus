dns_domain         = "jort.haus"
site               = "default"
cloudflare_zone_id = "699fb046c6fd4a29e5acde2b794a7722"

dns_hosts = {
  "*"                      = "10.1.12.20"
  "gaia-01.node"           = "10.1.10.1"
  "gaia-02.node"           = "10.1.10.2"
  "gaia-03.node"           = "10.1.10.3"
  "gaia-04.node"           = "10.1.10.4"
  "gaia-05.node"           = "10.1.10.5"
  "openbao.service"        = "10.1.11.10"
  "postgres.service"       = "10.1.11.11"
  "valkey.service"         = "10.1.11.12"
  "seaweed-master.service" = "10.1.11.13"
  "seaweed-filer.service"  = "10.1.11.14"
  "s3.service"             = "10.1.11.15"
  "k8s.service"            = "10.1.11.16"
  "pgbouncer.service"      = "10.1.11.17"
  "mc"                     = "10.1.12.10"
  "ssh.git"                = "10.1.12.21"
}

minecraft_public_hostname           = "mc"
minecraft_velocity_load_balancer_ip = "10.1.12.10"
forgejo_ssh_public_hostname         = "ssh.git"
forgejo_ssh_load_balancer_ip        = "10.1.12.21"
cloudflare_ddns_login               = "jort.haus"

frr_enable      = true
frr_description = "Jorthaus BGP configuration"
frr_router_id   = "10.1.0.1"
frr_router_as   = 64512
frr_node_as     = 64512

frr_neighbors = [
  {
    name    = "gaia-01"
    address = "10.1.10.1"
  },
  {
    name    = "gaia-02"
    address = "10.1.10.2"
  },
  {
    name    = "gaia-03"
    address = "10.1.10.3"
  },
  {
    name    = "gaia-04"
    address = "10.1.10.4"
  },
  {
    name    = "gaia-05"
    address = "10.1.10.5"
  }
]
