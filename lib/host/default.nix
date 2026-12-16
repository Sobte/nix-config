{ inputs, ... }:
{
  # default vars
  timeZone = "America/Los_Angeles";
  defaultLocale = "en_US.UTF-8";
  defaultUserShell = "fish";
  injectHomeUser = false;
  name = "meow";
  realName = "sobte";
  email = {
    address = "i@sobte.me";
    smtp.host = "pixel.mxrouting.net";
    imap.host = "pixel.mxrouting.net";
  };
  git = {
    sendEmail = {
      smtpuser = "noreply@sobte.me";
    };
    ignores = [
      ".Trash*"
      ".DS_Store"
    ];
    settings = {
      pull.rebase = true;
      rerere.enabled = true;
      column.ui = "auto";
      branch.sort = "-committerdate";
      init.defaultBranch = "main";
      diff.algorithm = "histogram";
      rebase.autostash = true;
    };
  };
  samba.client = {
    # home nas config
    home-nas = {
      hostUrl = inputs.hosts-secrets.lib.settings.domains.nas;
      binds = {
        "home-resources" = { };
        "home-shared" = { };
      };
    };
  };
  gpg = {
    signKey = "612A2672CCEDF205";
    encryptKey = "FEE8B702D71CAEB0";
  };
  # Because these keys can access all computers,
  # they are generated using fido2 and require a passphrase.
  # and it is not movable
  authorizedKeys.keys = [
    "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBCAtuUN2HxfkpZ5VKpZ3ZUrPT27Hj07WfJNGQXvnZ2626eLq1RR/cJfvoWbpKwPdAtbt1LATP+5D1XEfcFJGMjWKCKEWZIQjQ/Yes6dl65yHfwRemhlA0ERupZIkSaWZSg=="
  ];
  # nushell settings
  nushell.settings = builtins.fromTOML (builtins.readFile ./config/nushell.toml);
  # using toml here to benefit from schema & lsp
  starship.settings = builtins.fromTOML (builtins.readFile ./config/starship.toml);
  # foot settings
  foot.settings = builtins.fromTOML (builtins.readFile ./config/foot.toml);
  # wezterm settings
  wezterm.extraConfig = builtins.readFile ./config/wezterm.lua;
  # kde plasma settings
  # https://nix-community.github.io/plasma-manager/options.xhtml
  desktop.plasma = {
    # focus
    overrideConfig = true;
    # input
    input.keyboard = {
      numlockOnStartup = "on";
      layouts = [
        {
          layout = "us";
        }
      ];
    };
    # power management
    powerdevil = {
      AC = {
        autoSuspend.action = "nothing";
        powerButtonAction = "shutDown";
      };
    };
    # lockscreen
    kscreenlocker = {
      autoLock = true;
      timeout = 10;
      lockOnResume = true;
      appearance = {
        wallpaperSlideShow = {
          interval = 300;
          path = "${inputs.wallpapers}/wide";
        };
      };
    };
    # workspace
    workspace = {
      clickItemTo = "select";
      wallpaperSlideShow = {
        interval = 300;
        path = "${inputs.wallpapers}/wide";
      };
    };
    # kwin
    kwin = {
      effects = {
        blur.enable = true;
      };
      virtualDesktops = {
        names = [
          "Desktop 1"
          "Desktop 2"
        ];
        rows = 1;
      };
    };
    window-rules = [
      {
        description = "Maximize Remmina RDP connection windows";
        match = {
          window-class = {
            value = "org.remmina.Remmina";
            type = "exact";
            match-whole = false;
          };
          window-types = [ "normal" ];
          title = {
            value = "^(?!Remmina Remote Desktop Client$).+";
            type = "regex";
          };
        };
        apply = {
          maximizehoriz = {
            value = true;
            apply = "initially";
          };
          maximizevert = {
            value = true;
            apply = "initially";
          };
        };
      }
    ];
    # spectacle
    spectacle.shortcuts = {
      captureRectangularRegion = "F6";
    };
    # panels
    panels = [
      {
        height = 32;
        location = "bottom";
        widgets = [
          "org.kde.plasma.kickoff"
          "org.kde.plasma.pager"
          {
            name = "org.kde.plasma.icontasks";
            config = {
              General.launchers = [
                "applications:code.desktop"
                "applications:orca-ide.desktop"
                "applications:dev.zed.Zed.desktop"
                "applications:org.telegram.desktop.desktop"
                "applications:google-chrome.desktop"
                "applications:thunderbird.desktop"
                "applications:org.kde.dolphin.desktop"
                "applications:foot.desktop"
                "applications:vesktop.desktop"
                "applications:md.obsidian.Obsidian.desktop"
                "applications:org.remmina.Remmina.desktop"
                "applications:winbox.desktop"
              ];
            };
          }
          "org.kde.plasma.marginsseparator"
          "org.kde.plasma.systemtray"
          "org.kde.plasma.digitalclock"
          "org.kde.plasma.showdesktop"
        ];
      }
    ];
    # hotkeys
    hotkeys.commands = {
      "launch-ghostty" = {
        name = "Launch Ghostty";
        key = "Meta+Return";
        command = "ghostty";
      };
    };
    # fonts
    fonts = {
      general = {
        family = "Source Han Sans";
        pointSize = 10;
        styleStrategy.antialiasing = "prefer";
      };
      fixedWidth = {
        family = "Maple Mono NF";
        pointSize = 10;
        styleStrategy.antialiasing = "prefer";
      };
      small = {
        family = "Source Han Sans";
        pointSize = 8;
        styleStrategy.antialiasing = "prefer";
      };
      toolbar = {
        family = "Source Han Sans";
        pointSize = 10;
        styleStrategy.antialiasing = "prefer";
      };
      menu = {
        family = "Source Han Sans";
        pointSize = 10;
        styleStrategy.antialiasing = "prefer";
      };
      windowTitle = {
        family = "DejaVu Math TeX Gyre";
        pointSize = 10;
        styleStrategy.antialiasing = "prefer";
      };
    };
    # other config
    configFile = {
      # use fcitx5 as input method
      "kwinrc"."Wayland"."InputMethod" =
        "/run/current-system/sw/share/applications/org.fcitx.Fcitx5.desktop";
      # spectacle
      "spectaclerc"."Annotations"."annotationToolType" = 6;
      "spectaclerc"."Annotations"."rectangleShadow" = false;
      "spectaclerc"."Annotations"."rectangleStrokeColor" = "255,0,0";
      "spectaclerc"."General"."clipboardGroup" = "PostScreenshotCopyImage";
      "spectaclerc"."ImageSave"."preferredImageFormat" = "WEBP";
      "spectaclerc"."ImageSave"."translatedScreenshotsFolder" = "Screenshots";
      "spectaclerc"."VideoSave"."translatedScreencastsFolder" = "Screencasts";
      # disable baloofilerc indexing
      "baloofilerc"."Basic Settings"."Indexing-Enabled" = false;
    };
    # data file
    dataFile = {
      "dolphin/view_properties/global/.directory"."Settings"."HiddenFilesShown" = true;
    };
  };
  # catppuccin
  catppuccin = {
    global = {
      flavor = "macchiato";
      accent = "sky";
      sddm = {
        background = "${inputs.wallpapers}/wide/default";
        font = "Maple Mono NF";
        fontSize = "10";
        loginBackground = false;
      };
    };
    home = {
      flavor = "macchiato";
      accent = "sky";
      starship.enable = false;
      vscode.profiles.default.enable = false;
      zed.enable = false;
      opencode.enable = false;
    };
  };
  # zed-editor
  zed-editor = {
    extensions = [
      "nix"
      "elixir"
      "deno"
      "zig"
      "lua"
      "kotlin"
      "toml"
      "haskell"
      "latex"
      "env"
      "dockerfile"
      "make"
      "rainbow-csv"
    ];
    userKeymaps = [ ];
    userSettings = {
      # use direnv
      load_direnv = "shell_hook";
      base_keymap = "VSCode";
      ui_font_size = 16;
      buffer_font_size = 16;
      theme = {
        mode = "system";
        light = "Gruvbox Dark Hard";
        dark = "One Dark";
      };
      languages = {
        "Nix" = {
          "language_servers" = [
            "nixd"
            "!nil"
          ];
          "formatter" = {
            "external" = {
              "command" = "nixfmt";
              "arguments" = [
                "--quiet"
                "--"
              ];
            };
          };
        };
      };
    };
  };
  # pi coding agent (`cattery.cli-apps.tool.pi`)
  pi = {
    settings = builtins.fromJSON (builtins.readFile ./config/pi.json);
  };
  # wallpaper dir (`cattery.desktop.hyprland.theme.*`)
  wallpaper = {
    dir = "${inputs.wallpapers}/wide";
  };
}
