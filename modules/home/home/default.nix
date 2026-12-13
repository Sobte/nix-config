{
  config,
  lib,
  catteryNs,
  ...
}:
{
  home.stateVersion = lib.mkDefault "27.05";

  # Link the persisted HQ coordinator directory into the home root on dev machines.
  home.file = lib.mkIf config.${catteryNs}.room.desktop.dev.enable {
    "GEMINI.md".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Projects/own/hq/GEMINI.md";
    ".agents/skills.json".text = builtins.toJSON {
      entries = [
        { path = "~/Projects/own/hq/.agents/skills"; }
      ];
    };
  };
}
