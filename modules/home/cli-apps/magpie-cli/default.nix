{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.magpie-cli;
in
{
  options.${namespace}.cli-apps.magpie-cli = {
    enable = lib.mkEnableOption "Magpie CLI";
    persistence = lib.mkEnableOption "add Magpie data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.magpie-cli ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      xdg.config.directories = [ "magpie" ];
    };
  };
}
