{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.meshy-cli;
in
{
  options.${namespace}.cli-apps.meshy-cli = {
    enable = lib.mkEnableOption "meshy-cli";
    persistence = lib.mkEnableOption "add meshy-cli data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.meshy-cli ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      xdg.config.directories = [
        # Credentials (credentials.v2.json), catalog cache and operations
        # journal. MESHY_CONFIG_DIR can point elsewhere, but this is the
        # default on every platform.
        "meshy"
      ];
    };
  };
}
