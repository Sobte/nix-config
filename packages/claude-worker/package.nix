{
  lib,
  pkgs,
  claude-code,
  ...
}:

pkgs.writeShellApplication {
  name = "claude-worker";
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    git
    gnugrep
    jq
    util-linux
  ];
  # Resolve claude at build time so non-login shells do not depend on PATH.
  text = builtins.replaceStrings [ "__CLAUDE_BIN__" ] [ "${lib.getBin claude-code}/bin/claude" ] (
    builtins.readFile ./claude-worker.sh
  );
  meta = {
    description = "Wrapper around claude -p with per-task session reuse and prompt-cache stability";
    license = lib.licenses.mit;
    mainProgram = "claude-worker";
  };
}
