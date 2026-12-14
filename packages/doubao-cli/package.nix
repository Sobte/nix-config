{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeShellWrapper,
  glib,
  gnutls,
  libgcrypt,
  nspr,
  nss,
  ...
}:

let
  version = "2.40.2";

  # Upstream's npm package (`@bytedance/doubao-cli`) is only a thin installer /
  # updater shim that fetches these signed native runtime bundles listed in its
  # `artifacts.json`. Package the native bundles directly for reproducibility.
  sources = {
    x86_64-linux = fetchurl {
      url = "https://lf-flow-web-cdn.doubao.com/obj/flow-doubao/doubao_cli/${version}/doubao-cli-${version}-linux-x64-signed.tar.gz";
      hash = "sha256-Emb6AMTdA9cLeMESFmYWuvBqfcz8fyF6Av11jI9nmX8=";
    };
    aarch64-darwin = fetchurl {
      url = "https://lf-flow-web-cdn.doubao.com/obj/flow-doubao/doubao_cli/${version}/doubao-cli-${version}-darwin-arm64-signed-signed.tar.gz";
      hash = "sha256-ZO88c8g++80/5wj4ro/Xit7u/Fu/TwjehAWbhTkkh/w=";
    };
  };

  supportedPlatforms = builtins.attrNames sources;
in
stdenv.mkDerivation {
  pname = "doubao-cli";
  inherit version;

  src =
    sources.${stdenv.hostPlatform.system}
      or (throw "doubao-cli: unsupported system ${stdenv.hostPlatform.system}");

  nativeBuildInputs = [
    makeShellWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    glib
    gnutls
    libgcrypt
    nspr
    nss
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;
  # Upstream Linux binaries are already stripped with GNU build IDs, and
  # Darwin binaries carry upstream code signatures that must stay intact.
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/doubao-cli" "$out/bin"
    cp -a . "$out/lib/doubao-cli/"

    chmod +x \
      "$out/lib/doubao-cli/doubao" \
      "$out/lib/doubao-cli/doubao_mcp_helper" \
      "$out/lib/doubao-cli/file_utils_host" \
      "$out/lib/doubao-cli/sbox/crashpad_handler"

    makeShellWrapper "$out/lib/doubao-cli/doubao" "$out/bin/doubao" \
      --set DOUBAO_CLI_NO_UPDATE_CHECK 1

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    HOME="$(mktemp -d)" "$out/bin/doubao" --version
    HOME="$(mktemp -d)" "$out/bin/doubao" --help > /dev/null

    runHook postInstallCheck
  '';

  meta = {
    description = "ByteDance Doubao CLI for terminal and automation workflows";
    homepage = "https://www.doubao.com/";
    license = lib.licenses.unfree;
    mainProgram = "doubao";
    platforms = supportedPlatforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
