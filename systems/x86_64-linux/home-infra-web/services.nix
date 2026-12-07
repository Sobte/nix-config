{
  config,
  pkgs,
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  domain = inputs.hosts-secrets.lib.settings.domains.web;
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
in
{
  ${catteryNs} = {
    secrets = {
      hosts.global.files = {
        "www/singbox/mac.json" = { };
      };
    };
    services = {
      nginx = {
        enable = true;
        secrets.configNames = [ "${domain}.conf" ];
      };
      beszel = {
        enable = true;
        hub.enable = true;
        agent.enable = false;
      };
      wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
    };
  };

  ${namespace} = {
    services.graft-agent = {
      enable = true;
      serverUrl = "https://${graftDomain}";
      certs.${certificate} = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
    };

    # ports
    firewall.ports = [
      80
      443
    ];
  };

  systemd.services.sync-nginx-www = {
    description = "Sync secret to www directory";

    before = [ "nginx.service" ];
    after = [ "local-fs.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "root";
    };

    script = ''
      ${pkgs.coreutils}/bin/install -d -m 0755 /var/www /var/www/html
      ${pkgs.coreutils}/bin/install -d -m 0750 -o nginx -g nginx /var/www/html/singbox
      ${pkgs.coreutils}/bin/install -o nginx -g nginx -m 0400 "${
        config.${catteryNs}.secrets.hosts.global.files."www/singbox/mac.json".path
      }" /var/www/html/singbox/mac.json
    '';
  };
}
