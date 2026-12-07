{
  config,
  lib,
  pkgs,
  ...
}:

let
  fliqlo = pkgs.callPackage ../packages/fliqlo-saver.nix { };
  source = "${fliqlo}/Library/Screen Savers/Fliqlo.saver";
  target = "${config.home.homeDirectory}/Library/Screen Savers/Fliqlo.saver";
in
{
  # Copy a real bundle rather than symlinking into the read-only store, the
  # same layout a normal double-click install produces.
  home.activation.fliqloSaver = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    target="${target}"
    if [ -L "$target" ] || ! diff -rq "${source}" "$target" >/dev/null 2>&1; then
      run mkdir -p "$(dirname "$target")"
      run rm -rf "$target"
      run cp -R "${source}" "$target"
      run chmod -R u+w "$target"
    fi
  '';

  targets.darwin.currentHostDefaults."com.apple.screensaver".moduleDict = {
    moduleName = "Fliqlo";
    path = target;
    type = 0;
  };
}
