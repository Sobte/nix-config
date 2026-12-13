{
  inputs,
  system,
  host,
  namespace,
  catteryNs,
  ...
}:
{
  ${catteryNs} = {
    cli-apps = {
      dev-kit = {
        jujutsu.enable = true;
        git = {
          inherit (inputs.hosts-secrets.lib.settings.git.hosts.${host}) includes;
        };
      };
      tool = {
        installer.enable = true;
        codex.enable = true;
        claude-code.enable = true;
        opencode.enable = true;
        pi.enable = true;
        lark-cli.enable = true;
        feishu-cli.enable = true;
        ventoy.enable = true;
        tea = {
          enable = true;
          gitCredentialHelper.hosts = [
            "https://${inputs.hosts-secrets.lib.settings.domains.git}"
          ];
        };
      };
    };
    apps = {
      remote = {
        enable = true;
        needs = [
          "krdc"
          "remmina"
        ];
      };
      thunderbird = {
        enable = true;
        search.enable = true;
      };
      zoom-us.enable = true;
      ghostty.enable = true;
      foot.enable = true;
      slack.enable = true;
      jetbrains.enable = true;
    };
    room.desktop.dev = {
      enable = true;
      allDevKit = true;
    };
    desktop = {
      addons.catppuccin.enable = true;
      plasma.enable = true;
    };
    system.impermanence.enable = true;
  };

  services.ssh-agent = {
    enable = true;
  };

  # home block
  ${namespace} = {
    cli-apps.ssh.homeBlock.enable = true;
    cli-apps.meshy-cli.enable = true;
    cli-apps.qoder-cli.enable = true;
    apps.lark.enable = true;
    apps.orca-ide.enable = true;
    user.calendar.enable = true;
  };

  home.pointerCursor = {
    enable = true;
    name = "nhmeow-cursor";
    package = inputs.nhmeow-cursor.packages.${system}.nhmeow-cursor;
    size = 32;
  };

  # catppuccin.cursors.enable = true;
}
