{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceAddress = "10.1.11.18";
  serviceAddressV6 = "fdc8:5898:60c2:0001::53";
  dns = config.jorthaus.dns;
  zoneRecords = lib.concatMapStringsSep "\n" (
    record: "${record.owner} ${toString record.ttl} IN ${record.type} ${record.data}"
  ) dns.records;
  zoneFile = pkgs.writeText "jort.haus.zone" ''
    $ORIGIN jort.haus.
    $TTL 300

    @ IN SOA dns.jort.haus. hostmaster.jort.haus. (
      ${toString dns.serial}
      3600
      600
      604800
      300
    )
    @ IN NS dns.jort.haus.
    dns IN A ${serviceAddress}
    ${zoneRecords}
  '';
in
{
  options.jorthaus.dns = {
    serial = lib.mkOption {
      type = lib.types.ints.between 1 4294967295;
      default = 1;
      description = "SOA serial for the local jort.haus zone; increment it when records change.";
    };

    records = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            owner = lib.mkOption {
              type = lib.types.str;
              description = "Record owner relative to jort.haus.; use @ for the zone apex.";
            };

            type = lib.mkOption {
              type = lib.types.enum [
                "A"
                "AAAA"
                "CAA"
                "CNAME"
                "HTTPS"
                "MX"
                "NS"
                "PTR"
                "SRV"
                "SSHFP"
                "SVCB"
                "TLSA"
                "TXT"
              ];
              description = "DNS resource-record type.";
            };

            data = lib.mkOption {
              type = lib.types.str;
              description = "Resource data in RFC 1035 master-file syntax.";
            };

            ttl = lib.mkOption {
              type = lib.types.ints.positive;
              default = 300;
              description = "Record TTL in seconds.";
            };
          };
        }
      );
      default = [ ];
      description = "Resource records published in the local jort.haus master file.";
    };
  };

  config = {
    jorthaus.dns.serial = 2;
    jorthaus.routing.loopbackAddresses = [
      "${serviceAddress}/32"
      "${serviceAddressV6}/128"
    ];

    networking.firewall.allowedTCPPorts = [ 53 ];
    networking.firewall.allowedUDPPorts = [ 53 ];

    services.coredns = {
      enable = true;
      config = ''
        (common) {
          bind ${serviceAddress} ${serviceAddressV6}
          errors
          health 127.0.0.1:8080 {
            lameduck 5s
          }
          ready 127.0.0.1:8181
          prometheus :9153
          cache 30
          loop
          reload
          loadbalance
        }

        .:53 {
          import common
          forward . tls://1.1.1.1 tls://1.0.0.1 tls://2606:4700:4700::1111 tls://2606:4700:4700::1001 {
            tls_servername cloudflare-dns.com
            health_check 5s
          }
        }

        # This negative response tells Firefox to use the network-provided resolver in default DoH mode.
        use-application-dns.net:53 {
          import common
          template IN ANY {
            rcode NXDOMAIN
          }
        }

        jort.haus:53 {
          import common
          file ${zoneFile} jort.haus.
        }

        node.jort.haus:53 {
          import common
          forward . 127.0.0.1
        }
      '';
    };

    systemd.services.coredns = {
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
    };
  };
}
