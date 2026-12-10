{
  config,
  inputs,
  lib,
  namespace,
  pkgs,
  ...
}:
let
  adZone = inputs.hosts-secrets.lib.domains.zones.ad;
  realm = lib.toUpper adZone;
  kdc = inputs.hosts-secrets.lib.domains.ad.home-infra-dc01;
  adRootCa = inputs.hosts-secrets.lib.windows.adRootCa;
in
{
  options.${namespace}.system.adSmartcard.enable =
    lib.mkEnableOption "Active Directory smartcard (PKCS#11 and Kerberos PKINIT) client support";

  config = lib.mkIf config.${namespace}.system.adSmartcard.enable {
    services.pcscd.enable = lib.mkDefault true;
    environment.etc = {
      "pkcs11/modules/opensc.module".text = "module: ${pkgs.opensc}/lib/opensc-pkcs11.so\n";
      # Write krb5.conf directly instead of enabling security.krb5 so NixOS
      # does not inject pam_krb5 into local login or sudo PAM stacks.
      "krb5.conf".text = ''
        [libdefaults]
          default_realm = ${realm}
          dns_lookup_realm = false
          dns_lookup_kdc = true
          rdns = false

        [realms]
          ${realm} = {
            kdc = ${kdc}
            admin_server = ${kdc}
            pkinit_anchors = FILE:${adRootCa}
            pkinit_eku_checking = kpKDC
            pkinit_kdc_hostname = ${kdc}
          }

        [domain_realm]
          .${adZone} = ${realm}
          ${adZone} = ${realm}
      '';
    };
  };
}
