{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.jorthaus.heimdall;
  heimdallPackage = pkgs.callPackage ../../packages/heimdall.nix { };
  heimdallEnabled = config.services.bird.enable && cfg.services != { };
  heimdallConfig = pkgs.writeText "heimdall.json" (
    builtins.toJSON {
      interface = "lo";
      services = lib.mapAttrsToList (name: service: service // { inherit name; }) cfg.services;
    }
  );
in
{
  options.jorthaus.heimdall.services = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          address = lib.mkOption {
            type = lib.types.str;
            description = "IPv4 /32 or IPv6 /128 address managed on lo.";
          };

          command = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "Absolute executable path and arguments for the service health check.";
          };

          interval = lib.mkOption {
            type = lib.types.str;
            default = "2s";
            description = "Time between health checks, as a Go duration.";
          };

          timeout = lib.mkOption {
            type = lib.types.str;
            default = "1s";
            description = "Maximum duration of one health check, as a Go duration.";
          };

          rise = lib.mkOption {
            type = lib.types.ints.positive;
            default = 2;
            description = "Consecutive successful checks required before adding the service address.";
          };

          fall = lib.mkOption {
            type = lib.types.ints.positive;
            default = 3;
            description = "Consecutive failed checks required before removing the service address.";
          };
        };
      }
    );
    default = { };
    description = "Services whose anycast addresses Heimdall manages on this node.";
  };

  config = {
    boot.kernel.sysctl = lib.mkIf heimdallEnabled {
      "net.ipv4.ip_nonlocal_bind" = 1;
    };

    assertions = [
      {
        assertion = cfg.services == { } || config.services.bird.enable;
        message = "Heimdall services require services.bird.enable.";
      }
    ];

    jorthaus.prometheus.systemdServices = lib.optionals heimdallEnabled [
      {
        unit = "heimdall.service";
        sliver = "node";
        severity = "warning";
      }
    ];
    jorthaus.prometheus.localSystemdServices = lib.optionals heimdallEnabled [ "heimdall.service" ];

    systemd.services.heimdall = lib.mkIf heimdallEnabled {
      description = "Health-gated anycast service address manager";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      serviceConfig = {
        ExecStart = "${heimdallPackage}/bin/heimdall --config ${heimdallConfig}";
        Restart = "on-failure";
        RestartSec = "5s";
        DynamicUser = true;
        AmbientCapabilities = [ "CAP_NET_ADMIN" ];
        CapabilityBoundingSet = [ "CAP_NET_ADMIN" ];
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
      };
    };
  };
}
