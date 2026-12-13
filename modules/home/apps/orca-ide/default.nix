{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.apps.orca-ide;
in
{
  options.${namespace}.apps.orca-ide = {
    enable = lib.mkEnableOption "Orca IDE";
    persistence = lib.mkEnableOption "add Orca IDE data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.orca-ide ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # Orca home state: credentials, keybindings, agent hooks.
        ".orca"
      ];
      xdg.config.directories = [
        # Electron user data (app name "orca"): sessions, settings, caches.
        "orca"
      ];
    };
  };
}
