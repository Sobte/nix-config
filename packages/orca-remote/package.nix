{
  lib,
  stdenvNoCC,
  fetchurl,
  ...
}:

let
  # Orca IDE (packages/orca-ide) runs a managed server, `orcad`, on every SSH
  # host it connects to. It installs it under ~/.orca-remote: one slot per
  # Orca version (orcad-<version>) plus a Node runtime shared across versions,
  # at runtimes/node-<executableSha256>/bin/node.
  #
  # This package is a pre-seeded copy of that runtime. Orca accepts a cached
  # runtime when runtimes/node-<sha>/.verified exists and `sha256sum` of
  # bin/node equals its pin, so the binary is the unmodified upstream build.
  # It is not patched for NixOS: on NixOS hosts it runs through nix-ld, as do
  # the prebuilt files in the orcad slot (node-pty, @parcel/watcher,
  # orca-provider-exec, journal-file-lock).
  #
  # Pins come from the Orca bundle (app.asar, out/main/chunks/node-cli-startup
  # and resources/orcad-template/targets/*/.runtime-node). Re-check them
  # whenever orca-ide is bumped. A stale pin is harmless: Orca then installs
  # the runtime it wants next to this one.
  orcaVersion = "1.4.308";
  version = "24.22.3";

  sources = {
    x86_64-linux = {
      target = "linux-x64-glibc";
      archive = "node-v${version}-linux-x64.tar.gz";
      archiveSha256 = "061ec3e3062115705b56b51fa9cc330ab50d34b6969387d4e4b1a50c6809acc2";
      executableSha256 = "a7ec1b37e6ff9d187e4198c5b6df9a4eb1c74dd31804fb3bac55cc4ceca1ac01";
    };
    aarch64-linux = {
      target = "linux-arm64-glibc";
      archive = "node-v${version}-linux-arm64.tar.gz";
      archiveSha256 = "261af2af250dfd7e9f25cf151d1b2713a0adf8f10a9ad116c4947f68627affe8";
      executableSha256 = "8f9c2a55879e9705cb285b6cdd649d95df642c6720f052cb30f300d2677da99f";
    };
    aarch64-darwin = {
      target = "darwin-arm64";
      archive = "node-v${version}-darwin-arm64.tar.gz";
      archiveSha256 = "ff6e17d4874b76d272212b908cc020d6e815fba5a6c7eaaa06add725840307fd";
      executableSha256 = "ba7073582822078d8c90bca3facacc46690bc5366fab4b815aeef9148cd6e854";
    };
  };

  supportedPlatforms = builtins.attrNames sources;

  pin =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "orca-remote: unsupported system ${stdenvNoCC.hostPlatform.system}");

  # Path below ~/.orca-remote that Orca looks the runtime up at.
  runtimeDir = "runtimes/node-${pin.executableSha256}";
in
stdenvNoCC.mkDerivation {
  pname = "orca-remote";
  inherit version;

  src = fetchurl {
    url = "https://nodejs.org/dist/v${version}/${pin.archive}";
    hash = "sha256:${pin.archiveSha256}";
  };

  # Only bin/node is needed (about a third of the archive).
  unpackPhase = ''
    runHook preUnpack

    tar -xzf "$src" --strip-components=2 "${lib.removeSuffix ".tar.gz" pin.archive}/bin/node"

    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    dir="$out/share/orca-remote/${runtimeDir}"
    install -Dm755 node "$dir/bin/node"
    # Orca's "runtime verified" marker is an empty file.
    touch "$dir/.verified"

    runHook postInstall
  '';

  # Orca checks the executable's hash: no patchelf, no strip, and on Darwin
  # the upstream code signature must stay intact.
  dontFixup = true;

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    actual=$(sha256sum "$out/share/orca-remote/${runtimeDir}/bin/node" | cut -d' ' -f1)
    if [ "$actual" != "${pin.executableSha256}" ]; then
      echo "orca-remote: node executable hash $actual does not match Orca's pin" >&2
      exit 1
    fi

    runHook postInstallCheck
  '';

  passthru = {
    inherit
      orcaVersion
      runtimeDir
      sources
      ;
    inherit (pin) target executableSha256;
  };

  meta = {
    description = "Pinned Node runtime for Orca IDE's SSH-host server (~/.orca-remote)";
    homepage = "https://github.com/stablyai/orca";
    license = lib.licenses.mit;
    platforms = supportedPlatforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
