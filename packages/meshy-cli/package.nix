{
  lib,
  stdenvNoCC,
  fetchurl,
  ...
}:

let
  version = "1.1.1";

  # Upstream ships prebuilt, statically linked Go binaries in per-platform
  # tarballs. Hashes are pinned from the release's checksums.txt.
  sources = {
    x86_64-linux = fetchurl {
      url = "https://github.com/meshy-dev/meshy-cli/releases/download/v${version}/meshy-cli_${version}_linux_amd64.tar.gz";
      hash = "sha256-eCb51xh2RD7Cb4UmFB/KsfgpKwq2tsrngCqDNdjQgQ4=";
    };
    aarch64-linux = fetchurl {
      url = "https://github.com/meshy-dev/meshy-cli/releases/download/v${version}/meshy-cli_${version}_linux_arm64.tar.gz";
      hash = "sha256-Av+RbbZWfVhoZzEt76zfqwNQV3lSI5fI+JGXMtJcuRg=";
    };
    aarch64-darwin = fetchurl {
      url = "https://github.com/meshy-dev/meshy-cli/releases/download/v${version}/meshy-cli_${version}_darwin_arm64.tar.gz";
      hash = "sha256-0TcplydnEhLuGOJTCVhsQ44wsvkxh3w1yjwtT7IGH7A=";
    };
  };

  supportedPlatforms = builtins.attrNames sources;
in
stdenvNoCC.mkDerivation {
  pname = "meshy-cli";
  inherit version;

  src =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "meshy-cli: unsupported system ${stdenvNoCC.hostPlatform.system}");

  # The release tarballs have no top-level directory.
  sourceRoot = ".";

  # Upstream binaries are already stripped static executables.
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 meshy "$out/bin/meshy"
    # Upstream's npm package exposes the same program as both `meshy` and
    # `meshy-cli`, so mirror that here.
    ln -s meshy "$out/bin/meshy-cli"

    install -Dm644 LICENSE "$out/share/licenses/meshy-cli/LICENSE"
    install -Dm644 README.md "$out/share/doc/meshy-cli/README.md"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    "$out/bin/meshy" --version
    "$out/bin/meshy-cli" --version

    runHook postInstallCheck
  '';

  meta = {
    description = "Command-line interface for the Meshy API: text-to-3D, image-to-3D, text-to-motion and 3D asset utilities";
    homepage = "https://github.com/meshy-dev/meshy-cli";
    license = lib.licenses.mit;
    mainProgram = "meshy";
    platforms = supportedPlatforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
