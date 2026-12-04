{
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  domain = inputs.hosts-secrets.lib.settings.domains.graft;
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
in
{
  ${catteryNs}.services.wg-quick.configNames =
    inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];

  ${namespace} = {
    services = {
      graft-server = {
        enable = true;
        publicUrl = "https://${domain}";
      };

      graft-agent = {
        enable = true;
        serverUrl = "https://${domain}";
        certs.${certificate} = {
          group = "nginx";
          reloadServices = [ "nginx.service" ];
        };
      };

      nginx = {
        enable = true;
        configNames = [ "${domain}.conf" ];
      };
    };

    firewall.ports = [
      80
      443
    ];
  };
}
