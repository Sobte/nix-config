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

    # Auto-allow .envrc files inside Orca-managed git worktrees.
    programs.direnv.config.whitelist.prefix = [
      "${config.home.homeDirectory}/orca/workspaces"
    ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # Orca home state: credentials, keybindings, agent hooks.
        ".orca"
        # Orca-managed git worktrees (~/orca/workspaces).
        "orca"
      ];
      xdg.config.directories = [
        # Electron user data (app name "orca"): sessions, settings, caches.
        "orca"
      ];
    };
  };
}
