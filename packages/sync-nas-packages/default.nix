# Re-export from hosts-secrets so Hydra builds it as part of nix-config.
{ inputs, pkgs, ... }:
inputs.hosts-secrets.packages.${pkgs.stdenv.hostPlatform.system}.sync-nas-packages
