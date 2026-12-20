# IPv6 address plan

## Unique local addressing

Jorthaus reserves the ULA prefix `fdc8:5898:60c2::/48`. Its 40-bit Global ID
was generated randomly; the `/48` is the durable site prefix and should remain
stable. It provides 65,536 `/64` subnets. ULA addresses are for internal use
and are not Internet-routable.

The CoreDNS ULA listener, IPv6 BGP address family, node next-hop addresses,
Homelab gateway alias, and UniFi WAN IPv6 DNS upstream are applied. The WAN
IPv6 DNS configuration points to the CoreDNS ULA VIP; DHCPv6 and LAN client
DNS settings are unchanged. Homelab router advertisements advertise the ULA
prefix, so SLAAC-enabled clients may auto-configure ULA addresses. Kubernetes
dual-stack networking remains unconfigured.

| Subnet ID | Prefix | Purpose | Status |
| --- | --- | --- | --- |
| `0000` | `fdc8:5898:60c2:0000::/64` | Reserved; the `/48` is the site aggregate | Reserved |
| `0001` | `fdc8:5898:60c2:0001::/64` | Routed service VIPs; `fdc8:5898:60c2:0001::53/128` is the CoreDNS anycast listener | Applied; route verified |
| `0010` | `fdc8:5898:60c2:0010::/64` | Homelab transit; gateway `::1`, Gaia nodes `::11`–`::15` | Applied |
| `0011` | `fdc8:5898:60c2:0011::/64` | Personal LAN | Planned |
| `0012` | `fdc8:5898:60c2:0012::/64` | IoT LAN | Planned |
| `0100` | `fdc8:5898:60c2:0100::/64` | Kubernetes pod address space | Planned |
| `0101` | `fdc8:5898:60c2:0101::/64` | Kubernetes service address space | Planned |
| `0102`–`01ff` | — | Reserved for additional Kubernetes address spaces | Reserved |
| `0200`–`0fff` | — | Future routed services and network segments | Reserved |
| `1000`–`ffff` | — | Unallocated | Unallocated |

Use a distinct `/64` for each on-link LAN or VLAN. The Kubernetes pod and
service allocations are cluster address-space reservations, not LAN prefixes.
The `/64` service reservation is an allocation boundary; choose the final
Kubernetes ServiceCIDR length to match the K3s and Cilium dual-stack design.

## Implementation notes

- CoreDNS uses IPv4 anycast at `10.1.11.18` and is configured to bind the ULA
  VIP `fdc8:5898:60c2:0001::53`. BIRD exports only that `/128` in the IPv6
  address family, using each Gaia node's ULA as its next hop; UniFi FRR
  activates the IPv6 family for the existing IPv4 BGP peers. The route is
  deployed and verified; no AAAA record is published for the VIP.
- Cilium currently has Kubernetes IPAM and the IPv4 native-routing CIDR
  `10.42.0.0/16`; IPv6 pod and service networking are not configured.
- Gaia accepts IPv6 router advertisements on `bond0` with a stable prefix
  token. The Homelab router advertises the ULA prefix, so Gaia also receives a
  SLAAC ULA; the static node ULAs provide deterministic BGP next hops. The
  gateway alias provides the on-link route to those next hops. UniFi WAN IPv6
  DNS points to the CoreDNS ULA VIP; DHCPv6 DNS and LAN client DNS settings are
  unchanged.
- Keep pod and service prefixes cluster-internal unless and until routing and
  firewall policy explicitly allow access from LANs.
- Check this `/48` against any newly connected site, VPN, or upstream network
  before routing it there. The random Global ID minimizes collision risk but
  cannot account for networks outside this repository.
