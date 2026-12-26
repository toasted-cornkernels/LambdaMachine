# YouTube regularly changes its player in ways only a recent yt-dlp (and its
# EJS challenge solver) can follow; with a stale one, downloads hit 403s and
# fall back to worse formats. This bumps nixpkgs' yt-dlp until nixpkgs catches
# up, after which it passes nixpkgs' own through untouched.
{
  lib,
  yt-dlp,
  python3Packages,
  fetchFromGitHub,
  fetchPypi,
}:

let
  version = "2026.12.12";

  yt-dlp-ejs = python3Packages.yt-dlp-ejs.overridePythonAttrs {
    version = "0.9.0";
    # The wheel ships the solver already bundled, so no pnpm dependency hash.
    format = "wheel";
    pyproject = null;
    src = fetchPypi {
      pname = "yt_dlp_ejs";
      version = "0.9.0";
      format = "wheel";
      dist = "py3";
      python = "py3";
      hash = "sha256-JmRePG74z5/h7Nmfu8VsTiVx7gDQ5AW/BCuM7u1VZZs=";
    };
    pnpmDeps = null;
    nativeBuildInputs = [ ];
  };
in
if lib.versionAtLeast yt-dlp.version version then
  yt-dlp
else
  (yt-dlp.override {
    python3Packages = python3Packages.overrideScope (_: _: { inherit yt-dlp-ejs; });
  }).overridePythonAttrs
    {
      inherit version;
      src = fetchFromGitHub {
        owner = "yt-dlp";
        repo = "yt-dlp";
        tag = version;
        hash = "sha256-5cO2Eoym8PiAx0fk77C59Yrlk2+YcVaSwNdH7OT4Vzg=";
      };
    }
