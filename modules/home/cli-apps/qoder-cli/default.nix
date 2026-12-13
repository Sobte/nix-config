{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.qoder-cli;
in
{
  options.${namespace}.cli-apps.qoder-cli = {
    enable = lib.mkEnableOption "Qoder CLI";
    persistence = lib.mkEnableOption "add Qoder CLI data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.qoder-cli ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # User config root (QODER_CONFIG_DIR / --config-dir can override it):
        # auth and machine id, settings.json, sessions, agents, skills, hooks,
        # plugins, external commands and logs.
        ".qoder"
      ];
      xdg.config.directories = [
        # Device id on Linux ($XDG_CONFIG_HOME/Qoder/qodercli). macOS keeps it
        # under ~/Library/Application Support, which is not ephemeral.
        "Qoder/qodercli"
      ];
    };
  };
}
