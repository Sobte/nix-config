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

  cfg = config.${namespace}.services.graft-server;
  envSecret = "graft/env";
in
{
  options.${namespace}.services.graft-server = {
    enable = mkEnableOption "the Graft server with its environment secret";

    publicUrl = mkOption {
      type = types.str;
      description = "Public URL of the Graft server, for example `https://graft.example.com`.";
    };

    host = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Address the Graft server listens on.";
    };

    port = mkOption {
      type = types.port;
      default = 4000;
      description = "Port the Graft server listens on.";
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to open the Graft server port in the firewall.";
    };
  };

  config = mkIf cfg.enable {
    ${catteryNs}.secrets.hosts.global.files.${envSecret} = { };

    services.graft-server = {
      enable = true;
      inherit (cfg)
        host
        openFirewall
        port
        publicUrl
        ;
      environmentFile = config.${catteryNs}.secrets.hosts.global.files.${envSecret}.path;
    };
  };
}
