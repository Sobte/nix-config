{
  inputs,
  lib,
  catteryNs,
  pkgs,
  ...
}:
let
  hydra = inputs.hosts-secrets.lib.settings.hydra;
  runnerPackages = with pkgs; [
    # Core & archives
    git
    git-lfs
    gh
    jq
    yq-go
    curl
    wget
    aria2
    rclone
    awscli2
    gnutar
    gzip
    zstd
    unzip
    zip
    p7zip
    rsync

    # Native / C / C++ / Xcode & Apple packaging helpers
    gnumake
    cmake
    ninja
    meson
    pkg-config
    autoconf
    automake
    libtool
    ccache
    sccache
    protobuf
    xcbeautify
    create-dmg
    swiftformat
    swiftlint
    xcodegen
    tuist
    openssh

    # Unity / Game / Mobile (C#, iOS, Android, Audio & Texture assets)
    dotnet-sdk_8
    dotnet-sdk_9
    mono
    cocoapods
    fastlane
    ruby
    bundler
    android-tools
    jdk17
    jdk21
    gradle
    ffmpeg
    imagemagick
    libwebp
    oxipng
    pngquant
    sox
    vorbis-tools
    lame
    opus-tools

    # JS / TS / Web
    nodejs_22
    pnpm
    yarn
    bun
    deno

    # Python / Go / Rust
    python3
    uv
    go
    rustup
  ];

  mkRunner =
    {
      prefix,
      url,
      index,
      secretName,
    }:
    {
      inherit url secretName;
      name = "${prefix}-runner-macos-${lib.fixedWidthString 3 "0" (toString index)}";
      user = "kumo";
      group = "staff";
      extraLabels = [
        "m4"
        "ic-runner"
        "rosetta"
      ];
      extraPackages = runnerPackages;
      extraEnvironment = {
        LANG = "en_US.UTF-8";
        LC_ALL = "en_US.UTF-8";
        UNITY_CLI_PATH = "/Users/kumo/.unity/bin/unity";
        UNITY_HUB_PATH = "/Applications/Unity Hub.app/Contents/MacOS/Unity Hub";
        UNITY_EDITORS_DIR = "/Volumes/RunnerData/unity/editors";
        # Zero-code-change CI speedup & telemetry opt-out
        CMAKE_BUILD_PARALLEL_LEVEL = "8";
        CARGO_BUILD_JOBS = "8";
        RUSTC_WRAPPER = "${pkgs.sccache}/bin/sccache";
        CCACHE_MAXSIZE = "20G";
        SCCACHE_CACHE_SIZE = "20G";
        DOTNET_CLI_TELEMETRY_OPTOUT = "1";
        HOMEBREW_NO_AUTO_UPDATE = "1";
        HOMEBREW_NO_ANALYTICS = "1";
        FASTLANE_SKIP_UPDATE_CHECK = "1";
        FASTLANE_HIDE_CHANGELOG = "1";
      };
    };
in
{
  environment.systemPackages = runnerPackages;

  nix.settings = {
    extra-platforms = [ "x86_64-darwin" ];
    min-free = 30 * 1024 * 1024 * 1024;
    max-free = 60 * 1024 * 1024 * 1024;
  };

  # Route Xcode DerivedData and Unity Library/Editors onto the external SSD.
  system.activationScripts.postActivation.text = lib.mkAfter ''
    if [ -d /Volumes/RunnerData ] && [ "$(/usr/bin/stat -f %d /Volumes/RunnerData)" != "$(/usr/bin/stat -f %d /Volumes)" ]; then
      ${pkgs.coreutils}/bin/install -d -m 0750 -o kumo -g staff \
        /Volumes/RunnerData/cache/xcode-derived-data \
        /Volumes/RunnerData/cache/unity-library \
        /Volumes/RunnerData/unity/editors
      for homeDir in /Users/kumo /var/lib/github-runners/ic-runner-macos-001 /var/lib/github-runners/ic-runner-macos-002 /var/lib/github-runners/milthm-runner-macos-001 /var/lib/github-runners/milthm-runner-macos-002; do
        if [ -d "$homeDir" ]; then
          ${pkgs.coreutils}/bin/install -d -m 0750 -o kumo -g staff \
            "$homeDir/Library" \
            "$homeDir/Library/Logs" \
            "$homeDir/Library/Caches" \
            "$homeDir/Library/Preferences" \
            "$homeDir/Library/Application Support" \
            "$homeDir/Library/Developer" \
            "$homeDir/Library/Developer/Xcode"
          chown kumo:staff "$homeDir/Library" "$homeDir/Library/Developer"
          if [ ! -L "$homeDir/Library/Developer/Xcode/DerivedData" ]; then
            rm -rf "$homeDir/Library/Developer/Xcode/DerivedData"
            ln -s /Volumes/RunnerData/cache/xcode-derived-data "$homeDir/Library/Developer/Xcode/DerivedData"
            chown -h kumo:staff "$homeDir/Library/Developer/Xcode/DerivedData"
          fi
          if [ ! -L "$homeDir/Library/Unity" ]; then
            rm -rf "$homeDir/Library/Unity"
            ln -s /Volumes/RunnerData/cache/unity-library "$homeDir/Library/Unity"
            chown -h kumo:staff "$homeDir/Library/Unity"
          fi
        fi
      done
    fi
  '';

  ${catteryNs}.services = {
    hydra-builder = {
      enable = true;
      queueRunnerAddr = "http://${hydra.queueRunner.address}:${toString hydra.queueRunner.port}";
      settings = hydra.builders.home-box-mini;
    };

    github-runners = {
      enable = true;
      dataDir = "/Volumes/RunnerData";
      instances = {
        iteracoda-1 = mkRunner {
          prefix = "ic";
          url = "https://github.com/iteracoda";
          index = 1;
          secretName = "github-runner/iteracoda.token";
        };
        iteracoda-2 = mkRunner {
          prefix = "ic";
          url = "https://github.com/iteracoda";
          index = 2;
          secretName = "github-runner/iteracoda.token";
        };
        milthmdev-1 = mkRunner {
          prefix = "milthm";
          url = "https://github.com/MilthmDev";
          index = 1;
          secretName = "github-runner/milthmdev.token";
        };
        milthmdev-2 = mkRunner {
          prefix = "milthm";
          url = "https://github.com/MilthmDev";
          index = 2;
          secretName = "github-runner/milthmdev.token";
        };
      };
    };
  };
}
