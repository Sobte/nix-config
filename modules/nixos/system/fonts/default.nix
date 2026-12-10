{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  catCfg = config.${catteryNs}.system.fonts;
  cfg = config.${namespace}.system.fonts;
in
{
  options.${namespace}.system.fonts = {
    enable = lib.mkEnableOption "fontconfig CJK fallback defaults" // {
      default = catCfg.enable;
    };
  };

  config = lib.mkIf cfg.enable {
    fonts.packages = [
      pkgs.maple-mono.NF
      pkgs.maple-mono.NF-CN
    ];

    fonts.fontconfig = {
      # Plasma 6 sets `defaultFonts` without `mkDefault`, so override explicitly
      # to enforce English/Latin -> Simplified Chinese -> other CJK fallback order
      # under `en_US.UTF-8` (avoiding Japanese `MS Gothic` / Korean `Noto CJK KR`
      # from upstream `65-nonlatin.conf`).
      defaultFonts = {
        sansSerif = lib.mkForce [
          "Noto Sans"
          "Source Han Sans SC"
          "Noto Sans CJK SC"
          "Microsoft YaHei"
          "Source Han Sans TC"
          "Noto Sans CJK TC"
          "Source Han Sans"
          "Noto Sans CJK JP"
          "Source Han Sans K"
          "Noto Sans CJK KR"
          "DejaVu Sans"
        ];

        serif = lib.mkForce [
          "Noto Serif"
          "Source Han Serif SC"
          "Noto Serif CJK SC"
          "SimSun"
          "Source Han Serif TC"
          "Noto Serif CJK TC"
          "Source Han Serif"
          "Noto Serif CJK JP"
          "Source Han Serif K"
          "Noto Serif CJK KR"
          "DejaVu Serif"
        ];

        monospace = lib.mkForce [
          "Maple Mono NF"
          "Noto Sans Mono"
          "Maple Mono NF CN"
          "Noto Sans Mono CJK SC"
          "Source Han Sans HW SC"
          "Noto Sans Mono CJK TC"
          "Noto Sans Mono CJK JP"
          "Noto Sans Mono CJK KR"
          "DejaVu Sans Mono"
        ];

        emoji = lib.mkForce [
          "Noto Color Emoji"
        ];
      };

      # `defaultFonts` does not configure `system-ui` (used by `Segoe UI` via
      # `45-latin.conf`), which otherwise falls back to Japanese `Yu Gothic UI`
      # in `65-nonlatin.conf`. Also honor explicit non-SC CJK locale requests
      # (`zh-TW`, `zh-HK`, `ja`, `ko`) while keeping Latin fonts first.
      localConf = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
        <fontconfig>
          <alias binding="same">
            <family>system-ui</family>
            <prefer>
              <family>Noto Sans</family>
              <family>Source Han Sans SC</family>
              <family>Noto Sans CJK SC</family>
              <family>Microsoft YaHei UI</family>
              <family>Microsoft YaHei</family>
              <family>Source Han Sans TC</family>
              <family>Noto Sans CJK TC</family>
              <family>Source Han Sans</family>
              <family>Noto Sans CJK JP</family>
              <family>Source Han Sans K</family>
              <family>Noto Sans CJK KR</family>
              <family>DejaVu Sans</family>
            </prefer>
          </alias>

          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-tw</string>
            </test>
            <test name="family">
              <string>sans-serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Sans</string>
              <string>Source Han Sans TC</string>
              <string>Noto Sans CJK TC</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-hk</string>
            </test>
            <test name="family">
              <string>sans-serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Sans</string>
              <string>Source Han Sans HC</string>
              <string>Noto Sans CJK HK</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ja</string>
            </test>
            <test name="family">
              <string>sans-serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Sans</string>
              <string>Source Han Sans</string>
              <string>Noto Sans CJK JP</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ko</string>
            </test>
            <test name="family">
              <string>sans-serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Sans</string>
              <string>Source Han Sans K</string>
              <string>Noto Sans CJK KR</string>
            </edit>
          </match>

          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-tw</string>
            </test>
            <test name="family">
              <string>serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Serif</string>
              <string>Source Han Serif TC</string>
              <string>Noto Serif CJK TC</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-hk</string>
            </test>
            <test name="family">
              <string>serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Serif</string>
              <string>Source Han Serif HC</string>
              <string>Noto Serif CJK HK</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ja</string>
            </test>
            <test name="family">
              <string>serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Serif</string>
              <string>Source Han Serif</string>
              <string>Noto Serif CJK JP</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ko</string>
            </test>
            <test name="family">
              <string>serif</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Noto Serif</string>
              <string>Source Han Serif K</string>
              <string>Noto Serif CJK KR</string>
            </edit>
          </match>

          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-tw</string>
            </test>
            <test name="family">
              <string>monospace</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Maple Mono NF</string>
              <string>Noto Sans Mono</string>
              <string>Noto Sans Mono CJK TC</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh-hk</string>
            </test>
            <test name="family">
              <string>monospace</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Maple Mono NF</string>
              <string>Noto Sans Mono</string>
              <string>Noto Sans Mono CJK HK</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ja</string>
            </test>
            <test name="family">
              <string>monospace</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Maple Mono NF</string>
              <string>Noto Sans Mono</string>
              <string>Noto Sans Mono CJK JP</string>
            </edit>
          </match>
          <match target="pattern">
            <test name="lang" compare="contains">
              <string>ko</string>
            </test>
            <test name="family">
              <string>monospace</string>
            </test>
            <edit name="family" mode="prepend" binding="same">
              <string>Maple Mono NF</string>
              <string>Noto Sans Mono</string>
              <string>Noto Sans Mono CJK KR</string>
            </edit>
          </match>
        </fontconfig>
      '';
    };
  };
}
