{
  config,
  lib,
  namespace,
  catteryNs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  cfg = config.${namespace}.services.nginx;
in
{
  options.${namespace}.services.nginx = {
    enable = mkEnableOption "nginx with secret virtual hosts";

    configNames = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Virtual host files below `hosts/<host>/global/nginx/conf.d`.";
    };

    extraOptions = mkOption {
      type = types.attrs;
      default = { };
      description = "Additional options merged into `services.nginx`.";
    };
  };

  config = mkIf cfg.enable {
    ${catteryNs}.services.nginx = {
      enable = true;
      secrets.configNames = cfg.configNames;
      extraOptions = {
        recommendedGzipSettings = true;
        recommendedOptimisation = true;
        recommendedProxySettings = true;
        recommendedTlsSettings = true;
        serverTokens = false;
      }
      // cfg.extraOptions;
    };
  };
}
