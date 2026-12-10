{
  config,
  namespace,
  lib,
  catteryNs,
  inputs,
  host,
  pkgs,
  ...
}:
let
  inherit (lib.${namespace}.host.samba) client;
  hydra = inputs.hosts-secrets.lib.settings.hydra;
  archivesSecret = "samba/secrets/home-nas-archives.conf";
in
{
  imports = [
    ./hardware.nix
    ./split-dns.nix
  ];

  ${catteryNs} = {
    nix.secrets.enable = true;
    secrets.hosts.global.files.${archivesSecret} = {
      owner = "root";
      mode = "0400";
    };
    apps = {
      winbox = {
        enable = true;
        openFirewall = true;
      };
      game.gale.enable = true;
    };
    room.desktop = {
      dev.enable = true;
      game.enable = true;
    };
    desktop = {
      addons.catppuccin.enable = true;
      plasma.enable = true;
    };
    # use hashedPasswordFile
    user.useSecretPasswordFile = true;

    system = {
      boot.binfmt.enable = true;
      impermanence.enable = true;
      fileSystems.samba = {
        enable = true;
        client = lib.recursiveUpdate client {
          home-nas.binds."home-archives".secretsPath =
            config.${catteryNs}.secrets.hosts.global.files.${archivesSecret}.path;
        };
      };
      fonts.extraPackages = [ pkgs.windows11-fonts ];
    };
    services = {
      wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
      tailscale.enable = true;
      openssh.settings = {
        StreamLocalBindUnlink = true;
      };
      hydra-builder = {
        enable = true;
        queueRunnerAddr = "http://${hydra.queueRunner.address}:${toString hydra.queueRunner.port}";
        settings = hydra.builders.home-code-nixos;
      };
    };
  };

  # local-send
  programs.localsend = {
    enable = true;
  };

  ${namespace} = {
    system.adSmartcard.enable = true;

    # krdp ports
    firewall.ports = [
      6630
      80
      443
    ];
  };

}
