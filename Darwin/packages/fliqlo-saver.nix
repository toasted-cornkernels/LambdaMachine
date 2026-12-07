{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
}:

# The Homebrew cask (and Fliqlo 2.x) ship a menu-bar app on macOS 14+, which
# never shows up in the Screen Saver picker. 1.9.5 is the last .saver build.
stdenvNoCC.mkDerivation rec {
  pname = "fliqlo-saver";
  version = "1.9.5";

  src = fetchurl {
    url = "https://fliqlo.com/download/Fliqlo%20${version}.dmg";
    hash = "sha256-6scL5DxQOZf/UXbP7FoiQNgz+XSLXnN18m7P0iLQPus=";
    # Without a referer the site redirects to its homepage.
    curlOptsList = [
      "--referer"
      "https://fliqlo.com/screensaver/Mac"
    ];
  };

  # undmg only handles HFS+; this image is APFS. -sns- keeps 7-Zip from writing
  # xattrs out as "file:attr" files, which would break the code signature.
  nativeBuildInputs = [ _7zz ];
  unpackCmd = "7zz x -snld -sns- $curSrc Fliqlo.saver";
  sourceRoot = ".";

  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Library/Screen Savers"
    cp -R Fliqlo.saver "$out/Library/Screen Savers/"
    runHook postInstall
  '';

  meta = {
    description = "Flip clock screen saver";
    homepage = "https://fliqlo.com/";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.platforms.darwin;
  };
}
