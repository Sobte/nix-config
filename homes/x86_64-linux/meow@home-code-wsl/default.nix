{ namespace, catteryNs, ... }:
{
  ${catteryNs} = {
    room.desktop.wsl.enable = true;
    cli-apps = {
      cloudflared.enable = true;
      dev-kit.git.signing = {
        signer = "/mnt/e/Program Files (x86)/GnuPG/bin/gpg.exe";
      };
    };
  };

  ${namespace}.cli-apps.magpie-cli.enable = true;
}
