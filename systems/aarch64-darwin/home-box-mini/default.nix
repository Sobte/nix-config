{
  inputs,
  host,
  catteryNs,
  ...
}:
{
  imports = [
    ./system.nix
    ./services.nix
  ];

  ${catteryNs} = {
    user.name = "kumo";
    room.server.enable = true;
    services = {
      wg-quick = {
        enable = true;
        configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
      };
      openssh.extraConfig = ''
        StreamLocalBindUnlink yes
      '';
    };
  };

  system.stateVersion = 5;
}
