{ lib, name, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
in
{
  options = {
    hostname = mkOption {
      type = types.str;
      default = name;
      description = "Node hostname.";
    };

    system = mkOption {
      type = types.enum [
        "x86_64-linux"
        "aarch64-linux"
      ];
      description = "Target system architecture.";
    };

    facter = mkOption {
      type = types.path;
      description = "Path to the nixos-facter report for this node.";
    };

    slivers.etcd.enable = mkEnableOption "the etcd sliver";
    slivers.openbao.enable = mkEnableOption "the OpenBao sliver";
    slivers.postgres.enable = mkEnableOption "the Patroni/Postgres sliver";
    slivers.pgbouncer.enable = mkEnableOption "the PgBouncer sliver";
    slivers.valkey.enable = mkEnableOption "the Valkey sliver";
    slivers.nats = {
      enable = mkEnableOption "the NATS sliver";
      start = mkEnableOption "starting the NATS server";
      pki.enable = mkEnableOption "NATS route certificate issuance through OpenBao PKI";
    };
    slivers.victorialogs.enable = mkEnableOption "the VictoriaLogs sliver";
    slivers.fluentBit.enable = mkEnableOption "the Fluent Bit sliver";
    slivers.forgejoRunner.enable = mkEnableOption "Forgejo Actions runners";
    slivers.nodeExporter.enable = mkEnableOption "the Prometheus node exporter";
    slivers.prometheus.enable = mkEnableOption "the Prometheus server";
    slivers.alertmanager.enable = mkEnableOption "the Prometheus Alertmanager";
    slivers.k3s = {
      enable = mkEnableOption "the k3s sliver";
      bootstrapOnly = mkEnableOption "the k3s secret bootstrap path without starting k3s";

      role = mkOption {
        type = types.enum [
          "controlplane"
          "dataplane"
        ];
        default = "dataplane";
        description = "k3s node role.";
      };
    };
    slivers.seaweedfs = {
      enable = mkEnableOption "the SeaweedFS sliver";

      role = mkOption {
        type = types.enum [
          "controlplane"
          "dataplane"
        ];
        default = "dataplane";
        description = "SeaweedFS node role.";
      };

      pgbouncer.enable = mkEnableOption "PgBouncer for SeaweedFS filer metadata";

      topology = {
        dataCenter = mkOption {
          type = types.str;
          default = "home";
          description = "SeaweedFS data center label for this node.";
        };

        rack = mkOption {
          type = types.str;
          default = name;
          description = "SeaweedFS rack label for this node.";
        };
      };
    };

    ipam = {
      interface = mkOption {
        type = types.str;
        description = "Primary uplink interface name.";
      };

      nameservers = mkOption {
        type = types.listOf types.str;
        default = [ "10.1.0.1" ];
        description = "Static DNS servers for the node.";
      };

      ulaAddress = mkOption {
        type = types.str;
        description = "Stable ULA address for the node on the Homelab LAN.";
      };

      ipv4 = {
        address = mkOption {
          type = types.str;
          description = "Static IPv4 address.";
        };

        prefixLength = mkOption {
          type = types.ints.between 0 32;
          description = "IPv4 prefix length.";
        };

        gateway = mkOption {
          type = types.str;
          description = "IPv4 default gateway.";
        };
      };
    };

    install = {
      systemDisk = mkOption {
        type = types.nullOr (
          types.submodule {
            options = {
              device = mkOption {
                type = types.str;
                description = "Disko install target for the OS disk.";
              };

              bootSize = mkOption {
                type = types.str;
                default = "1G";
                description = "EFI system partition size.";
              };

              swapSize = mkOption {
                type = types.str;
                default = "16G";
                description = "Swap partition size.";
              };

              rootLabel = mkOption {
                type = types.str;
                default = "nixos";
                description = "Filesystem label for the Btrfs root disk.";
              };

              bootLabel = mkOption {
                type = types.str;
                default = "BOOT";
                description = "Filesystem label for the EFI system partition.";
              };
            };
          }
        );
        default = null;
        description = "Install-time Disko configuration for the OS disk.";
      };

      dataDisks = mkOption {
        type = types.listOf (
          types.submodule {
            options = {
              name = mkOption {
                type = types.str;
                description = "Logical name for the data disk in Disko.";
              };

              device = mkOption {
                type = types.str;
                description = "Install target for the data disk.";
              };

              fsType = mkOption {
                type = types.str;
                default = "xfs";
                description = "Filesystem format for the data disk.";
              };

              label = mkOption {
                type = types.str;
                description = "Filesystem label for the data disk.";
              };

              mountpoint = mkOption {
                type = types.str;
                description = "Mount point for the data disk.";
              };

              mountOptions = mkOption {
                type = types.nullOr (types.listOf types.str);
                default = null;
                description = "Optional mount options for the data disk.";
              };

              projects = mkOption {
                type = types.attrsOf (
                  types.submodule {
                    options = {
                      quota = mkOption {
                        type = types.str;
                        description = "Hard XFS project quota as a whole GiB value with a lowercase g suffix.";
                      };
                      enforce = mkOption {
                        type = types.bool;
                        default = false;
                        description = "Whether this project's XFS quota is enforced on this host.";
                      };
                    };
                  }
                );
                default = { };
                description = "Storage projects allocated from this data disk.";
              };
            };
          }
        );
        default = [ ];
        description = "Additional data disks managed by Disko.";
      };
    };

    disk = {
      root = {
        device = mkOption {
          type = types.str;
          description = "Runtime root filesystem device.";
        };

        fsType = mkOption {
          type = types.str;
          description = "Runtime root filesystem type.";
        };

        btrfs = {
          enable = mkEnableOption "Btrfs ephemeral-root support";

          rootSubvolume = mkOption {
            type = types.str;
            default = "root";
            description = "Subvolume mounted at /.";
          };

          oldRootsSubvolume = mkOption {
            type = types.str;
            default = "old_roots";
            description = "Subvolume that stores rotated old roots.";
          };

          persistentSubvolume = mkOption {
            type = types.str;
            default = "persistent";
            description = "Subvolume mounted at /persistent.";
          };

          nixSubvolume = mkOption {
            type = types.str;
            default = "nix";
            description = "Subvolume mounted at /nix.";
          };

          oldRootsRetentionDays = mkOption {
            type = types.int;
            default = 30;
            description = "How many days to retain rotated old roots.";
          };
        };
      };

      boot = {
        device = mkOption {
          type = types.str;
          description = "Runtime boot filesystem device.";
        };

        fsType = mkOption {
          type = types.str;
          description = "Runtime boot filesystem type.";
        };

        options = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Mount options for /boot.";
        };
      };

      swap.device = mkOption {
        type = types.str;
        description = "Runtime swap device.";
      };
    };
  };
}
