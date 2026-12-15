{
  inputs,
  system,
  namespace,
  lib,
  catteryNs,
  ...
}:
{
  ${catteryNs} = {
    cli-apps = {
      dev-kit = {
        jujutsu.enable = true;
      };
      tool = {
        installer.enable = true;
        codex.enable = true;
        claude-code.enable = true;
        opencode.enable = true;
        pi.enable = true;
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
      hyprland.theme.caelestia = {
        enable = true;
        settings = {
          appearance = {
            transparency.enabled = true;
          };
          background = {
            wallpaperEnabled = true;
          };
          paths.wallpaperDir = lib.${namespace}.host.wallpaper.dir;
          general.idle = {
            lockBeforeSleep = true;
            inhibitWhenAudio = true;
            timeouts = [
              {
                timeout = 600; # 10 min
                idleAction = "lock";
              }
              {
                timeout = 900; # 15 min
                idleAction = "dpms off";
                returnAction = "dpms on";
              }
              {
                timeout = 1800; # 30 min
                idleAction = [
                  "systemctl"
                  "suspend-then-hibernate"
                ];
              }
            ];
          };
          launcher = {
            useFuzzy = {
              apps = true;
            };
          };
        };
      };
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
