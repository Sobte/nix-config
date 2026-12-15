{
  inputs,
  lib,
  pkgs,
  system,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  mkGithubCredentialConfig =
    account:
    let
      helper = [
        ""
        ''!f() { test "$1" = get || return 0; printf 'username=x-access-token\npassword=%s\n' "$(${lib.getExe pkgs.gh} auth token -u ${account})"; }; f''
      ];
    in
    {
      credential = {
        "https://github.com".helper = helper;
        "https://gist.github.com".helper = helper;
      };
    };

  gitIncludes = map (
    include:
    let
      account = include.ghAccount or null;
      baseInclude = builtins.removeAttrs include [ "ghAccount" ];
    in
    if account == null then
      baseInclude
    else
      baseInclude
      // {
        contents = lib.recursiveUpdate (baseInclude.contents or { }) (mkGithubCredentialConfig account);
      }
  ) inputs.hosts-secrets.lib.settings.git.hosts.${host}.includes;
in
{
  ${catteryNs} = {
    cli-apps = {
      dev-kit = {
        jujutsu.enable = true;
        git = {
          includes = gitIncludes;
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
    cli-apps.doubao-cli.enable = true;
    apps.lark.enable = true;
    apps.magpie.enable = true;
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
