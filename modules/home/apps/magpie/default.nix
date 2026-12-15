{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.apps.magpie;
in
{
  options.${namespace}.apps.magpie = {
    enable = lib.mkEnableOption "Magpie";
    persistence = lib.mkEnableOption "add Magpie data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.magpie ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      xdg.config.directories = [ "magpie" ];
    };
  };
}
