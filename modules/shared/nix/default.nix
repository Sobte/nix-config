{
  lib,
  config,
  namespace,
  inputs,
  ...
}:
let
  cfg = config.${namespace}.nix;
in
{
  options.${namespace}.nix = {
    enable = lib.mkEnableOption "nix" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    nix = {
      settings = {
        substituters = [
          "https://${inputs.hosts-secrets.lib.settings.domains.hydra}"
          "https://hyprland.cachix.org"
          "https://cache.numtide.com"
        ];

        trusted-public-keys = [
          inputs.hosts-secrets.lib.settings.hydra.cache.publicKey
          "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        ];
      };
    };
  };
}
