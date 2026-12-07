{
  pkgs,
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  domain = inputs.hosts-secrets.lib.settings.domains.pwd;
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
in
{
  ${catteryNs}.services = {
    postgresql = {
      enable = true;
      package = pkgs.postgresql_19;
      ensureDatabases = [ "vaultwarden" ];
      ensureUsers = [
        {
          name = "vaultwarden";
          ensureDBOwnership = true;
        }
      ];
    };
    vaultwarden = {
      enable = true;
      dbBackend = "postgresql";
    };
    nginx = {
      enable = true;
      secrets.configNames = [ "${domain}.conf" ];
    };
    wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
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
      47315
    ];
  };
}
