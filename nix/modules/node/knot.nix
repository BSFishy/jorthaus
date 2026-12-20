{
  config,
  host,
  hostInventory,
  lib,
  pkgs,
  ...
}:
let
  primaryHost = "gaia-01";
  zoneName = "node.jort.haus";
  transferKeyId = "knot-xfr";
  isPrimary = host.hostname == primaryHost;
  hostNames = builtins.attrNames hostInventory;
  peerNames = lib.filter (name: name != host.hostname) hostNames;
  secretHosts = if isPrimary then hostNames else [ host.hostname ];
  ownSecretName = "knot-ddns-${host.hostname}";
  primaryAddress = hostInventory.${primaryHost}.ipam.ipv4.address;
  zoneFilePath = "/var/lib/knot/zones/${zoneName}.zone";

  zoneFile = pkgs.writeText "node-jort-haus.zone" ''
    $ORIGIN ${zoneName}.
    $TTL 300

    @ IN SOA ${primaryHost}.${zoneName}. hostmaster.${zoneName}. (
      1
      3600
      600
      604800
      300
    )
    ${lib.concatMapStringsSep "\n" (name: "@ IN NS ${name}.${zoneName}.") hostNames}
    ${lib.concatMapStringsSep "\n" (
      name: "${name} IN A ${hostInventory.${name}.ipam.ipv4.address}"
    ) hostNames}
  '';

  ddnsAcl = lib.listToAttrs (
    map (name: {
      name = "ddns-${name}";
      value = {
        action = "update";
        key = "${name}.${zoneName}.";
        update-owner = "key";
        update-owner-match = "equal";
        update-type = [
          "A"
          "AAAA"
        ];
      };
    }) hostNames
  );

  acl =
    if isPrimary then
      {
        allow-xfr = {
          action = "transfer";
          address = map (name: hostInventory.${name}.ipam.ipv4.address) peerNames;
          key = transferKeyId;
        };
      }
      // ddnsAcl
    else
      {
        allow-notify = {
          action = "notify";
          address = primaryAddress;
          key = transferKeyId;
        };
      };

  remoteNames = if isPrimary then peerNames else [ primaryHost ];
  remotes = lib.genAttrs remoteNames (name: {
    address = hostInventory.${name}.ipam.ipv4.address;
    key = transferKeyId;
  });

  zoneAcl =
    if isPrimary then [ "allow-xfr" ] ++ map (name: "ddns-${name}") hostNames else [ "allow-notify" ];

  zoneRole =
    if isPrimary then
      {
        notify = peerNames;
      }
    else
      {
        master = primaryHost;
      };

  ddnsKeyPath = config.age.secrets.${ownSecretName}.path;

  updater = pkgs.writeShellApplication {
    name = "jorthaus-node-dns-update";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.iproute2
      pkgs.knot-dns
    ];
    text = ''
      ipv4_address="$(ip -4 -o addr show dev bond0 scope global | awk '
        $3 == "inet" {
          split($4, address, "/")
          count++
          value = address[1]
        }
        END {
          if (count == 1) print value
        }
      ')"
      if [[ -z "$ipv4_address" ]]; then
        echo "Expected exactly one global IPv4 address on bond0" >&2
        exit 1
      fi

      # Publish only preferred global-unicast SLAAC addresses, not temporary or stale ones.
      ipv6_address="$(ip -6 -o addr show dev bond0 scope global | awk '
        $3 == "inet6" && $5 == "scope" && $6 == "global" &&
        $0 !~ / temporary| deprecated| tentative| dadfailed/ {
          split($4, address, "/")
          if (address[1] ~ /^[23]/) {
            print address[1]
            exit
          }
        }
      ')"

      current_a="$(kdig "@$KNOT_PRIMARY" "$NODE_OWNER" A +short | sort -u)"
      current_aaaa="$(kdig "@$KNOT_PRIMARY" "$NODE_OWNER" AAAA +short | sort -u)"

      if [[ "$current_a" == "$ipv4_address" && "$current_aaaa" == "$ipv6_address" ]]; then
        exit 0
      fi

      tsig_secret="$(awk -F ': *' '/^[[:space:]]*secret:/ { print $2; exit }' "$KNOT_DDNS_KEY_CONFIG")"
      test -n "$tsig_secret"

      key_file="$(mktemp /run/jorthaus-node-dns-key.XXXXXX)"
      trap 'rm -f "$key_file"; unset tsig_secret' EXIT
      chmod 0600 "$key_file"
      printf 'hmac-sha256:%s:%s\n' "$NODE_OWNER" "$tsig_secret" > "$key_file"
      unset tsig_secret

      {
        printf 'server %s\n' "$KNOT_PRIMARY"
        printf 'zone %s.\n' "$DNS_ZONE"
        printf 'ttl 120\n'
        printf 'update delete %s A\n' "$NODE_OWNER"
        printf 'update add %s 300 A %s\n' "$NODE_OWNER" "$ipv4_address"
        printf 'update delete %s AAAA\n' "$NODE_OWNER"
        if [[ -n "$ipv6_address" ]]; then
          printf 'update add %s 120 AAAA %s\n' "$NODE_OWNER" "$ipv6_address"
        fi
        printf 'send\n'
      } | knsupdate -k "$key_file"
    '';
  };
in
{
  age.secrets = {
    "knot-transfer-key" = {
      file = ../../../secrets/knot-transfer-key.age;
      owner = "knot";
      group = "knot";
      mode = "0400";
    };
  }
  // lib.listToAttrs (
    map (name: {
      name = "knot-ddns-${name}";
      value = {
        file = ../../../secrets + "/knot-ddns-${name}.age";
        owner = if isPrimary then "knot" else "root";
        group = if isPrimary then "knot" else "root";
        mode = "0400";
      };
    }) secretHosts
  );

  services.knot = {
    enable = true;
    keyFiles = [
      config.age.secrets."knot-transfer-key".path
    ]
    ++ lib.optionals isPrimary (map (name: config.age.secrets."knot-ddns-${name}".path) hostNames);
    settings = {
      server.listen = [
        "127.0.0.1@53"
        "${host.ipam.ipv4.address}@53"
      ];
      remote = remotes;
      inherit acl;
      zone.${zoneName} = {
        file = zoneFilePath;
      }
      // zoneRole
      // {
        acl = zoneAcl;
      };
    };
  };

  jorthaus.persistence.directories = [
    {
      directory = "/var/lib/knot";
      user = "knot";
      group = "knot";
      mode = "0700";
    }
  ];

  systemd.services.knot = {
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # Seed only after StateDirectory's persistent mount is ready; preserve DDNS state.
    preStart = ''
      ${pkgs.coreutils}/bin/install -d -m 0700 /var/lib/knot/zones
      if [ ! -e ${lib.escapeShellArg zoneFilePath} ]; then
        ${pkgs.coreutils}/bin/install -m 0600 ${lib.escapeShellArg (toString zoneFile)} ${lib.escapeShellArg zoneFilePath}
      fi
    '';
  };

  systemd.services.jorthaus-node-dns-update = {
    description = "Publish this node's A and stable SLAAC AAAA records";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    environment = {
      DNS_ZONE = zoneName;
      KNOT_DDNS_KEY_CONFIG = ddnsKeyPath;
      KNOT_PRIMARY = primaryAddress;
      NODE_OWNER = "${host.hostname}.${zoneName}.";
    };
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${updater}/bin/jorthaus-node-dns-update";
    };
  };

  systemd.timers.jorthaus-node-dns-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnActiveSec = "1m";
      OnUnitActiveSec = "1m";
      RandomizedDelaySec = "15s";
    };
  };
}
