{ namespace, catteryNs, ... }:
{
  ${catteryNs}.room.desktop.dev = {
    enable = true;
  };

  # home block
  ${namespace} = {
    cli-apps.ssh.homeBlock.enable = true;
    cli-apps.meshy-cli.enable = true;
    cli-apps.qoder-cli.enable = true;
    cli-apps.doubao-cli.enable = true;
    apps.magpie.enable = true;
    apps.orca-ide.enable = true;
  };
}
