{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.doubao-cli;
in
{
  options.${namespace}.cli-apps.doubao-cli = {
    enable = lib.mkEnableOption "Doubao CLI";
    persistence = lib.mkEnableOption "add Doubao CLI data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.doubao-cli ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # User skills and workspace-level CLI configuration (~/.doubao).
        ".doubao"
      ];
      xdg.data.directories = [
        # Primary Linux data root ($XDG_DATA_HOME/doubao_cli): local random
        # encryption keys (keys/), device identity & login session
        # (doubao-cli-pc-login/), network state (aha_net/), and logs.
        # macOS stores this under ~/Library/Application Support/doubao_cli,
        # which is not ephemeral.
        "doubao_cli"
      ];
    };

    # Doubao CLI enforces mode 0700 on $XDG_DATA_HOME/doubao_cli before writing
    # its local device identity and encryption key store (otherwise device
    # registration fails with store_error=3). Home Manager's impermanence module
    # creates persisted directories with mode 0755 and strips `mode` attributes,
    # so tighten permissions on Linux activation.
    home.activation.doubaoCliDataDirMode = lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        dataDir=${lib.escapeShellArg "${config.xdg.dataHome}/doubao_cli"}
        if [ -d "$dataDir" ]; then
          run chmod 0700 "$dataDir"
        fi
      ''
    );
  };
}
