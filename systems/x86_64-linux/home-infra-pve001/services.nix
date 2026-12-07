{
  pkgs,
  lib,
  system,
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
  installCert = pkgs.writeShellScript "pve-graft-cert" ''
    set -euo pipefail
    cat /etc/graft/certs/_wildcard_.home.oop.icu/fullchain.pem \
      > /etc/pve/local/pveproxy-ssl.pem
    umask 077
    cat /etc/graft/certs/_wildcard_.home.oop.icu/privkey.pem \
      > /etc/pve/local/pveproxy-ssl.key
    systemctl --no-block try-restart pveproxy.service
  '';
in
{
  ${catteryNs} = {
    system = {
      network.enable = false;
      boot.kernel = {
        useLatestZfsCompatible = true;
      };
    };
    services = {
      wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
    };
  };

  # import pve pkgs
  nixpkgs.overlays = with inputs; [
    proxmox-nixos.overlays.${system}
  ];

  # fix
  services.openssh.settings = {
    AcceptEnv = lib.mkForce [
      "LANG"
      "LC_*"
    ];
  };

  # pve
  services.proxmox-ve = {
    enable = true;
    ipAddress = inputs.hosts-secrets.lib.keys.computed.${host}.endpoint.hostName;
  };

  # pve zfs (optional)
  networking.hostId = "fc37a9f8"; # head -c 8 /etc/machine-id
  boot.supportedFilesystems = [ "zfs" ];
  environment.systemPackages = with pkgs; [
    zfs
    # nfs
    nfs-utils
  ];

  # systemd network
  networking.useNetworkd = true;

  # Make vmbr0 bridge visible in Proxmox web interface
  services.proxmox-ve.bridges = [ "vmbr0" ];

  # Actually set up the vmbr0 bridge
  systemd.network.networks."10-lan" = {
    matchConfig.Name = [
      "enp1s0"
      "enp2s0"
    ];
    networkConfig = {
      Bridge = "vmbr0";
      DHCP = "no";
      IPv6AcceptRA = false;
    };
    linkConfig = {
      RequiredForOnline = "no";
    };
  };

  systemd.network.netdevs."vmbr0" = {
    netdevConfig = {
      Name = "vmbr0";
      Kind = "bridge";
    };
  };

  systemd.network.networks."10-vmbr0" = {
    matchConfig.Name = "vmbr0";
    networkConfig = {
      IPv6AcceptRA = true;
      DHCP = "ipv4";
    };
    linkConfig.RequiredForOnline = "routable";
  };

  ${namespace} = {
    services.graft-agent = {
      enable = true;
      serverUrl = "https://${graftDomain}";
      certs.${certificate} = {
        group = "root";
      };
    };

    firewall.ports = [
      80
      443
    ];
  };

  systemd.services.pve-ssl-graft = {
    description = "Install the Graft certificate for pveproxy";
    wantedBy = [ "multi-user.target" ];
    after = [ "pve-cluster.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = installCert;
    };
  };

  systemd.paths.pve-ssl-graft = {
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      PathModified = "/etc/graft/certs/_wildcard_.home.oop.icu/fullchain.pem";
      Unit = "pve-ssl-graft.service";
    };
  };
}
