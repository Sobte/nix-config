{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.orca-remote;
  inherit (cfg.package) runtimeDir;
in
{
  # For SSH hosts that Orca IDE connects to, not for the machine running the
  # desktop app. Orca still uploads and manages its server itself; this only
  # pre-seeds the pinned Node runtime so hosts need not download it from
  # nodejs.org. On NixOS the runtime and the uploaded native files need
  # nix-ld (programs.nix-ld.enable).
  options.${namespace}.cli-apps.orca-remote = {
    enable = lib.mkEnableOption "the Orca IDE SSH-host runtime in ~/.orca-remote";
    package = lib.mkPackageOption pkgs "orca-remote" { };
    persistence = lib.mkEnableOption "add Orca's SSH-host server data to impermanence" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    # Per-file links, so the directories stay writable for Orca. Orca may
    # already have downloaded the identical (hash-checked) runtime here, so
    # replacing it is safe.
    home.file.".orca-remote/${runtimeDir}" = {
      source = "${cfg.package}/share/orca-remote/${runtimeDir}";
      recursive = true;
      force = true;
    };

    # Auto-allow .envrc files inside Orca-managed git worktrees.
    programs.direnv.config.whitelist.prefix = [
      "${config.home.homeDirectory}/orca/workspaces"
    ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # orcad version slots, the Node runtimes, activation records, server
        # state snapshots, terminal history and logs. Without it every reboot
        # re-uploads the server and loses its projects, tabs and terminals.
        ".orca-remote"
      ];
    };
  };
}
