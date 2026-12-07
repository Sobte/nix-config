{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  corednsUser = "coredns";
  corednsGroup = "coredns";
  # DNS inventory and the Corefile both live in hosts-secrets. nix-config only
  # generates the per-view hosts files and wires the service up.
  dns = inputs.hosts-secrets.lib.keys.dns;
  zones = inputs.hosts-secrets.lib.settings.zones;
  corefile = builtins.readFile (
    inputs.hosts-secrets + "/hosts/home-infra-dns/global/coredns/Corefile"
  );

  mkRecords =
    addr:
    lib.foldl' (
      acc: entry:
      let
        ip = entry.${addr} or null;
        names = lib.filter (name: !(lib.hasSuffix ".${zones.ad}" name)) (entry.names or [ ]);
      in
      if ip == null || names == [ ] then
        acc
      else
        acc
        // {
          ${ip} = lib.unique ((acc.${ip} or [ ]) ++ names);
        }
    ) { } (lib.attrValues dns);

  wgRecords = mkRecords "wg";
  lanRecords = mkRecords "lan";

  mkHosts =
    records:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        ip: names: "${ip} ${lib.concatStringsSep " " (lib.sort (a: b: a < b) names)}"
      ) records
    )
    + "\n";

  hostsWg = pkgs.writeText "coredns-hosts-wg" (mkHosts wgRecords);
  hostsLan = pkgs.writeText "coredns-hosts-lan" (mkHosts lanRecords);
  hostsDefault = hostsWg;
in
{
  services.coredns = {
    enable = true;
    config = corefile;
  };

  users.groups.${corednsGroup} = { };

  users.users.${corednsUser} = {
    isSystemUser = true;
    group = corednsGroup;
  };

  systemd.services.coredns = {
    wants = [ "graft-agent.service" ];
    after = [ "graft-agent.service" ];
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = corednsUser;
      Group = corednsGroup;
      SupplementaryGroups = [ "tls-certs" ];
    };
  };

  environment.etc."coredns/hosts.wg".source = hostsWg;
  environment.etc."coredns/hosts.lan".source = hostsLan;
  environment.etc."coredns/hosts.default".source = hostsDefault;

  systemd.services.coredns.restartTriggers = [
    hostsWg
    hostsLan
    hostsDefault
  ];
}
