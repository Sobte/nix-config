# Overlays every package from numtide/llm-agents.nix onto pkgs, except the
# attrs listed in `excluded`. It lives outside `overlays/<name>/default.nix`
# because purr does not pass `inputs` to auto-discovered overlays, so flake.nix
# wires it in through `extraOverlays`. Local `packages/` are applied after
# overlays and therefore still win for any name they define.
inputs: _: prev:
let
  inherit (prev) lib;

  llmPkgs = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system} or { };

  excluded = [
    # Not a package.
    "default"
    # Build helpers that would replace the nixpkgs functions.
    "buildNpmPackage"
    "fetchPnpmDeps"
    # Same attr name but an unrelated program in nixpkgs.
    "orca" # GNOME screen reader, required by services.orca
    "amp" # Amp text editor
    "asc" # unrelated tool
    "executor" # unrelated tool
    "formatter" # unrelated tool
    "fx" # JSON viewer
    "td" # unrelated tool
    "trellis" # FPGA place and route
    "vix" # unrelated tool
    # General purpose tools that are not AI agents, keep them on nixpkgs.
    "but"
    "docker-sbx"
    "dolt"
    "gitbutler"
    "handy"
    "voxtype"
  ];

  # nixpkgs or cattery attr -> llm-agents package name
  aliases = {
    pi-coding-agent = "pi";
    orca-ide = "orca";
    github-copilot-cli = "copilot-cli";
    cursor-cli = "cursor-agent";
  };
in
lib.filterAttrs (name: pkg: lib.isDerivation pkg && !(lib.elem name excluded)) llmPkgs
// lib.mapAttrs (_: name: llmPkgs.${name}) (lib.filterAttrs (_: name: llmPkgs ? ${name}) aliases)
