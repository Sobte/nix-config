{
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
  dnsDomain = inputs.hosts-secrets.lib.settings.domains.dns;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
in
{
  imports = [ ./coredns.nix ];

  users.groups.tls-certs = { };

  systemd.services.nginx.serviceConfig.SupplementaryGroups = [ "tls-certs" ];

  ${catteryNs}.services.wg-quick.configNames =
    inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];

  ${namespace} = {
    services = {
      graft-agent = {
        enable = true;
        serverUrl = "https://${graftDomain}";
        certs.${certificate} = {
          group = "tls-certs";
          reloadServices = [
            "coredns.service"
            "nginx.service"
          ];
        };
      };

      nginx = {
        enable = true;
        configNames = [ "${dnsDomain}.conf" ];
      };
    };

    firewall.ports = [
      53
      80
      443
      853
    ];
  };
}
