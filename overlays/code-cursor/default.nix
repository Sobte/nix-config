_: prev: {
  # Store the Safe Storage key in the Secret Service via libsecret so other
  # tools (e.g. Orca) can look it up with `secret-tool`.
  code-cursor =
    if prev.stdenv.hostPlatform.isLinux then
      prev.code-cursor.override {
        commandLineArgs = "--password-store=gnome-libsecret";
      }
    else
      prev.code-cursor;
}
