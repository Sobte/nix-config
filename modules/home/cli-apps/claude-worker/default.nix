{
  lib,
  config,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.claude-worker;

  # Only install alongside claude-code.
  claudeEnabled = config.${catteryNs}.cli-apps.tool.claude-code.enable;
in
{
  options.${namespace}.cli-apps.claude-worker = {
    enable = lib.mkEnableOption "claude-worker" // {
      default = true;
    };
  };

  config = lib.mkIf (cfg.enable && claudeEnabled) {
    home.packages = [ pkgs.claude-worker ];
  };
}
