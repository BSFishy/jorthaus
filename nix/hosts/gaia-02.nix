{
  hostname = "gaia-02";
  system = "x86_64-linux";
  facter = ./gaia-02-facter.json;

  slivers = {
    openbao.enable = true;
    etcd.enable = true;
    postgres.enable = true;
    pgbouncer.enable = true;
    valkey.enable = true;
    nats = {
      enable = true;
      start = true;
      pki.enable = true;
    };
    victorialogs.enable = true;
    fluentBit.enable = true;
    forgejoRunner.enable = true;
    nodeExporter.enable = true;
    prometheus.enable = true;
    k3s = {
      enable = true;
      role = "controlplane";
    };
    seaweedfs = {
      enable = true;
      role = "controlplane";
      pgbouncer.enable = true;
    };
  };

  ipam = {
    interface = "enp1s0";
    nameservers = [ "10.1.11.18" ];
    ulaAddress = "fdc8:5898:60c2:0010::12";
    ipv4 = {
      address = "10.1.10.2";
      prefixLength = 16;
      gateway = "10.1.0.1";
    };
  };

  install = {
    systemDisk = {
      device = "/dev/disk/by-id/nvme-TWSC_TSC3AN1T0-F6Q10S_TTSQA255FX00385";
      bootSize = "1G";
      swapSize = "16G";
    };

    dataDisks = [
      {
        name = "storage";
        device = "/dev/disk/by-id/nvme-Samsung_SSD_990_EVO_Plus_2TB_S7U6NU0Y708885P";
        label = "storage";
        mountpoint = "/srv/storage";
        projects = {
          seaweedfs = {
            quota = "1600g";
            enforce = true;
          };
          victorialogs = {
            quota = "100g";
            enforce = true;
          };
          prometheus = {
            quota = "25g";
            enforce = true;
          };
          nats = {
            quota = "20g";
            enforce = true;
          };
        };
      }
    ];
  };

  disk = {
    root = {
      device = "/dev/disk/by-label/nixos";
      fsType = "btrfs";
      btrfs = {
        enable = true;
      };
    };

    boot = {
      device = "/dev/disk/by-label/BOOT";
      fsType = "vfat";
      options = [
        "fmask=0077"
        "dmask=0077"
      ];
    };

    swap = {
      device = "/dev/disk/by-partlabel/swap";
    };
  };
}
