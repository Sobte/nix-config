_: prev:
let
  libraryPath = prev.lib.makeLibraryPath [
    prev.opensc
    prev.p11-kit
  ];
in
{
  remmina =
    if prev.stdenv.hostPlatform.isLinux then
      prev.symlinkJoin {
        name = "${prev.remmina.name}-pkcs11";
        paths = [ prev.remmina ];
        nativeBuildInputs = [ prev.makeBinaryWrapper ];
        inherit (prev.remmina) meta;
        passthru = prev.remmina.passthru or { };

        postBuild = ''
          for program in remmina remmina-file-wrapper; do
            if [ -e "$out/bin/$program" ]; then
              rm "$out/bin/$program"
              makeWrapper "${prev.remmina}/bin/$program" "$out/bin/$program" \
                --prefix LD_LIBRARY_PATH : "${libraryPath}"
            fi
          done

          desktopFile=share/applications/org.remmina.Remmina.desktop
          if [ -e "$out/$desktopFile" ]; then
            rm "$out/$desktopFile"
            sed "s|${prev.remmina}/bin/remmina|$out/bin/remmina|g" \
              "${prev.remmina}/$desktopFile" > "$out/$desktopFile"
          fi
        '';
      }
    else
      prev.remmina;
}
