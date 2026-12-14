{
  config,
  lib,
  pkgs,
  namespace,
  catteryNs,
  ...
}:
let
  cfg = config.${namespace}.cli-apps.doubao-cli;

  sandboxedPackage = pkgs.writeShellScriptBin "doubao" ''
    set -euo pipefail

    data_dir="''${XDG_DATA_HOME:-$HOME/.local/share}/doubao_cli"
    if [ ! -d "$data_dir" ]; then
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$data_dir"
    fi
    ${pkgs.coreutils}/bin/mkdir -p "$HOME/.doubao"

    # Share Doubao CLI's per-user LocalControl socket directory and sandbox /tmp
    # across sandbox invocations so locks in $XDG_DATA_HOME/doubao_cli/control/,
    # sockets in /tmp/dcli-<uid>, and Chromium Mojo IPC sockets under /tmp
    # remain mutually reachable without exposing host /tmp.
    uid="$(${pkgs.coreutils}/bin/id -u)"
    socket_dir="/tmp/dcli-$uid"
    if [ ! -d "$socket_dir" ]; then
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$socket_dir"
    fi
    sandbox_tmp="/tmp/dcli-$uid-tmp"
    if [ ! -d "$sandbox_tmp" ]; then
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$sandbox_tmp"
    fi

    # Locate the workspace argument, remembering where it is so that it can be
    # rewritten to the directory which is actually mounted.
    target_dir=""
    cwd_index=-1
    cwd_prefix=""
    args=("$@")
    i=0
    while [ "$i" -lt "''${#args[@]}" ]; do
      arg="''${args[$i]}"
      case "$arg" in
        --)
          break
          ;;
        -p)
          # The prompt may itself start with "-C".
          i=$((i + 1))
          ;;
        -C|--cwd)
          if [ $((i + 1)) -lt "''${#args[@]}" ]; then
            i=$((i + 1))
            cwd_index=$i
            cwd_prefix=""
            target_dir="''${args[$i]}"
          fi
          ;;
        -C*)
          cwd_index=$i
          cwd_prefix="-C"
          target_dir="''${arg#-C}"
          ;;
        --cwd=*)
          cwd_index=$i
          cwd_prefix="--cwd="
          target_dir="''${arg#--cwd=}"
          ;;
      esac
      i=$((i + 1))
    done

    if [ -z "$target_dir" ]; then
      target_dir="$PWD"
    fi

    realpath_m() {
      ${pkgs.coreutils}/bin/realpath -m -- "$1"
    }

    # Whether path $1 equals or lies below directory $2.
    is_within() {
      [[ "$1" == "$2" || "$1" == "''${2%/}"/* ]]
    }

    home_real="$(realpath_m "$HOME")"
    target_real="$(realpath_m "$target_dir")"

    # Secrets are also reachable through the impermanence backing store.
    home_roots=("$home_real" "/persistent$home_real")
    secret_paths=()
    for root in "''${home_roots[@]}"; do
      for rel in .ssh .gnupg .config/gh .config/orca .aws .kube Projects/own/hosts-secrets; do
        secret_paths+=("$(realpath_m "$root/$rel")")
      done
    done
    if [ -n "''${XDG_RUNTIME_DIR:-}" ]; then
      secret_paths+=("$(realpath_m "$XDG_RUNTIME_DIR")")
    fi

    # Refuse workspaces which contain $HOME or live inside a secret directory.
    unsafe=0
    for root in "''${home_roots[@]}"; do
      if is_within "$root" "$target_real"; then
        unsafe=1
      fi
    done
    for secret in "''${secret_paths[@]}"; do
      if is_within "$target_real" "$secret"; then
        unsafe=1
      fi
    done

    bwrap_args=(
      --die-with-parent
      --dev /dev
      --proc /proc
      --bind "$sandbox_tmp" /tmp
      --bind "$socket_dir" "$socket_dir"
      --ro-bind /nix /nix
      --ro-bind /etc /etc
      --ro-bind /run/current-system /run/current-system
      --ro-bind-try /run/systemd/resolve /run/systemd/resolve
      --ro-bind-try /run/nscd /run/nscd
      --tmpfs /bin
      --ro-bind ${lib.escapeShellArg (lib.getExe pkgs.bashInteractive)} /bin/bash
      --symlink /bin/bash /bin/sh
      --tmpfs /usr/bin
      --ro-bind ${lib.escapeShellArg (lib.getExe' pkgs.coreutils "env")} /usr/bin/env
      --ro-bind ${lib.escapeShellArg (lib.getExe' pkgs.findutils "find")} /usr/bin/find
      --tmpfs "$HOME"
      --bind "$data_dir" "$data_dir"
      --bind "$HOME/.doubao" "$HOME/.doubao"
    )

    workspace=""
    if [ "$unsafe" = 0 ] && [ -d "$target_real" ]; then
      workspace="$target_real"
      bwrap_args+=(--bind "$workspace" "$workspace")
      # Hide secret directories located below the workspace (e.g. ~/Projects).
      for secret in "''${secret_paths[@]}"; do
        if [ -d "$secret" ] && is_within "$secret" "$workspace"; then
          bwrap_args+=(--tmpfs "$secret")
        fi
      done
    else
      safe_ws="$HOME/.doubao/workspace"
      ${pkgs.coreutils}/bin/mkdir -p "$safe_ws"
      bwrap_args+=(--chdir "$safe_ws")
      if [ "$unsafe" = 1 ]; then
        echo "doubao: sandbox does not expose $target_real, using $safe_ws as workspace" >&2
        workspace="$safe_ws"
      fi
    fi

    if [ -n "$workspace" ]; then
      if [ "$unsafe" = 0 ]; then
        bwrap_args+=(--chdir "$workspace")
      fi
      # A relative -C would otherwise be resolved again from the new directory.
      if [ "$cwd_index" -ge 0 ]; then
        args[cwd_index]="$cwd_prefix$workspace"
      fi
    fi

    ${lib.concatMapStringsSep "\n" (p: ''
      extra_rw=${lib.escapeShellArg p}
      extra_rw="''${extra_rw/#\~\//$HOME/}"
      if [ "$extra_rw" = "~" ]; then
        extra_rw="$HOME"
      fi
      if [ -e "$extra_rw" ]; then
        bwrap_args+=(--bind "$extra_rw" "$extra_rw")
      fi
    '') cfg.sandbox.extraReadWritePaths}

    ${lib.concatMapStringsSep "\n" (p: ''
      extra_ro=${lib.escapeShellArg p}
      extra_ro="''${extra_ro/#\~\//$HOME/}"
      if [ "$extra_ro" = "~" ]; then
        extra_ro="$HOME"
      fi
      if [ -e "$extra_ro" ]; then
        bwrap_args+=(--ro-bind "$extra_ro" "$extra_ro")
      fi
    '') cfg.sandbox.extraReadOnlyPaths}

    exec ${lib.escapeShellArg (lib.getExe pkgs.bubblewrap)} \
      "''${bwrap_args[@]}" \
      -- ${lib.escapeShellArg (lib.getExe cfg.package)} "''${args[@]}"
  '';

  effectivePackage =
    if cfg.sandbox.enable && pkgs.stdenv.hostPlatform.isLinux then sandboxedPackage else cfg.package;
in
{
  options.${namespace}.cli-apps.doubao-cli = {
    enable = lib.mkEnableOption "Doubao CLI";
    package = lib.mkPackageOption pkgs "doubao-cli" { };
    persistence = lib.mkEnableOption "add Doubao CLI data to impermanence" // {
      default = true;
    };
    sandbox = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = pkgs.stdenv.hostPlatform.isLinux;
        description = "Wrap Doubao CLI in a bubblewrap sandbox on Linux to isolate $HOME secrets.";
      };
      extraReadWritePaths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Additional host paths to bind-mount read-write into the Doubao CLI sandbox. These are explicit opt-ins and are not filtered for secrets.";
      };
      extraReadOnlyPaths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Additional host paths to bind-mount read-only into the Doubao CLI sandbox. These are explicit opt-ins and are not filtered for secrets.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ effectivePackage ];

    ${catteryNs}.system.impermanence = lib.mkIf cfg.persistence {
      directories = [
        # User skills and workspace-level CLI configuration (~/.doubao).
        ".doubao"
      ];
      xdg.data.directories = [
        # Primary Linux data root ($XDG_DATA_HOME/doubao_cli): local random
        # encryption keys (keys/), device identity & login session
        # (doubao-cli-pc-login/), network state (aha_net/), and logs.
        # macOS stores this under ~/Library/Application Support/doubao_cli,
        # which is not ephemeral.
        "doubao_cli"
      ];
    };

    # Doubao CLI enforces mode 0700 on $XDG_DATA_HOME/doubao_cli before writing
    # its local device identity and encryption key store (otherwise device
    # registration fails with store_error=3). Home Manager's impermanence module
    # creates persisted directories with mode 0755 and strips `mode` attributes,
    # so tighten permissions on Linux activation.
    home.activation.doubaoCliDataDirMode = lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        dataDir=${lib.escapeShellArg "${config.xdg.dataHome}/doubao_cli"}
        if [ -d "$dataDir" ]; then
          run chmod 0700 "$dataDir"
        fi
      ''
    );
  };
}
