{
  lib,
  stdenv,
  python3Packages,
  fetchFromGitHub,
  # Pitch shifting needs ffmpeg's rubberband filter, which only ffmpeg-full ships
  # prebuilt; anything smaller means compiling ffmpeg on the Pi.
  ffmpeg-full,
  yt-dlp,
  deno,
  pulseaudio,
  # yt-dlp has a JS challenge solver for YouTube that needs a runtime on PATH.
  jsRuntime ? deno,
}:

let
  python = python3Packages;
  flask-smorest = python.callPackage ./flask-smorest.nix { };
in
python.buildPythonApplication rec {
  pname = "pikaraoke";
  version = "1.23.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "vicwomg";
    repo = "pikaraoke";
    tag = version;
    hash = "sha256-txcmtNx7Lr6vC6ahU0W5Msxok5oILU+jLB3PRv0JG48=";
  };

  patches = [ ./socketio-loopback-origins.patch ];

  # yt-dlp breaks whenever YouTube changes, so it is invoked as a separate
  # executable that can be swapped for a newer one with `.override { yt-dlp = ...; }`
  # instead of being frozen into this Python environment.
  postPatch = ''
    substituteInPlace pikaraoke/lib/youtube_dl.py \
      --replace-fail 'yt_dlp_cmd = [sys.executable, "-m", "yt_dlp"]' \
                     'yt_dlp_cmd = ["${lib.getExe yt-dlp}"]'
  '';

  build-system = [ python.hatchling ];

  dependencies =
    with python;
    [
      flask
      qrcode
      pypng
      psutil
      requests
      flask-paginate
      flask-smorest
      babel
      flask-babel
      ffmpeg-python
      flask-socketio
      gevent
    ]
    ++ lib.optional (!stdenv.hostPlatform.isLinux) sounddevice;

  # nixpkgs trails upstream's floor by a patch release or two.
  pythonRelaxDeps = [
    "flask"
    "flask-socketio"
    "yt-dlp"
  ];
  pythonRemoveDeps = [ "yt-dlp" ];

  # Upstream compiles translations into the package directory on first start,
  # which is read-only in the store, and hatchling drops the gitignored .mo files.
  postInstall = ''
    ${lib.getExe' python.babel "pybabel"} compile -f \
      -d $out/${python.python.sitePackages}/pikaraoke/translations
  '';

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath (
      [
        ffmpeg-full
        yt-dlp
        jsRuntime
      ]
      # pactl, for server-side microphone passthrough.
      ++ lib.optional stdenv.hostPlatform.isLinux pulseaudio
    ))
  ];

  nativeCheckInputs = with python; [
    pytestCheckHook
    pytest-mock
  ];

  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  # These assert the exact `python -m yt_dlp` command that postPatch replaces.
  disabledTests = [
    "test_basic_command"
    "test_calls_with_version_flag"
  ];

  pythonImportsCheck = [ "pikaraoke" ];

  meta = {
    description = "Karaoke server with a YouTube-backed song library and a browser splash screen";
    homepage = "https://github.com/vicwomg/pikaraoke";
    changelog = "https://github.com/vicwomg/pikaraoke/blob/${src.tag}/pikaraoke/CHANGELOG.md";
    license = lib.licenses.gpl3Only;
    mainProgram = "pikaraoke";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
