{
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  filterDomain = inputs.hosts-secrets.lib.settings.domains.filter;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
in
{
  ${catteryNs}.services = {
    adguardhome = {
      enable = true;
      openFirewall = false;
    };

    wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
  };

  ${namespace} = {
    services = {
      graft-agent = {
        enable = true;
        serverUrl = "https://${graftDomain}";
        certs.${certificate} = {
          group = "nginx";
          reloadServices = [ "nginx.service" ];
        };
      };

      nginx = {
        enable = true;
        configNames = [ "${filterDomain}.conf" ];
      };
    };

    firewall.ports = [
      53
      80
      443
    ];
  };
}
