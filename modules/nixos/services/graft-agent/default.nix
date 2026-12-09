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

  cfg = config.${namespace}.services.graft-agent;
  tokenSecret = "graft/token";
in
{
  options.${namespace}.services.graft-agent = {
    enable = mkEnableOption "the Graft host agent with its token secret";

    serverUrl = mkOption {
      type = types.str;
      description = "URL of the Graft server, for example `https://graft.example.com`.";
    };

    interval = mkOption {
      type = types.str;
      default = "5m";
      description = "Time between certificate pulls.";
    };

    certs = mkOption {
      type = types.attrs;
      default = { };
      description = "Certificate delivery settings, keyed by certificate domain.";
    };
  };

  config = mkIf cfg.enable {
    ${catteryNs} = {
      secrets.hosts.global.files.${tokenSecret} = { };
      system.impermanence.directories = [ "/etc/graft" ];
    };

    services.graft-agent = {
      enable = true;
      inherit (cfg) serverUrl;
      tokenFile = config.${catteryNs}.secrets.hosts.global.files.${tokenSecret}.path;
      inherit (cfg) certs interval;
    };
  };
}
