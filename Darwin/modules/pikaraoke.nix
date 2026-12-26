# PiKaraoke, a karaoke server whose songs come from YouTube, run by launchd
# whenever this user is logged in. Phones on the same network queue songs
# from the QR code on the splash screen, which is where songs play.
#
# Logs: ~/Library/Logs/pikaraoke.log
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.pikaraoke;
  pkgDir = ../../Common/packages/pikaraoke;

  baseUrl = "http://127.0.0.1:${toString cfg.port}";
  logFile = "${config.home.homeDirectory}/Library/Logs/pikaraoke.log";

  waitForServer = path: ''
    until /usr/bin/curl --silent --fail --output /dev/null ${baseUrl}${path}; do
      sleep 2
    done
  '';

  serverArgs = [
    # The splash screen is opened in Safari (or any browser on the LAN), so
    # the server never launches a browser of its own.
    "--headless"
    # Upgrades replace yt-dlp in place, which cannot work in the Nix store;
    # bump it through `package` instead.
    "--skip-youtubedl-upgrade"
    "--port"
    (toString cfg.port)
    "--download-path"
    cfg.songsDir
  ]
  ++ lib.optionals (cfg.url != null) [
    "--url"
    cfg.url
  ]
  ++ cfg.extraArgs;

  startServer = pkgs.writeShellScript "pikaraoke-start" ''
    set -euo pipefail
    mkdir -p ${lib.escapeShellArg cfg.songsDir}
    args=()
    ${lib.optionalString (cfg.adminPasswordFile != null) ''
      args+=(--admin-password "$(< ${lib.escapeShellArg cfg.adminPasswordFile})")
    ''}
    exec ${lib.getExe cfg.package} ${lib.escapeShellArgs serverArgs} "''${args[@]}"
  '';

  # Asks the running server to download each declared song it does not have
  # yet, so files are named and indexed exactly as for a download from the UI.
  syncSongs = pkgs.writeShellScript "pikaraoke-sync-songs" ''
    set -euo pipefail
    ${waitForServer "/"}
    ${lib.concatMapStrings (song: ''
      if [ -n "$(/usr/bin/find ${lib.escapeShellArg cfg.songsDir} \
           -name ${lib.escapeShellArg "*---${song.youtubeId}.*"} \
           ! -name '*.part' ! -name '*.ytdl' -print -quit)" ]; then
        echo ${lib.escapeShellArg "Already have ${song.title}"}
      else
        echo ${lib.escapeShellArg "Downloading ${song.title}"}
        ${lib.getExe pkgs.jq} -n \
          --arg url ${lib.escapeShellArg "https://www.youtube.com/watch?v=${song.youtubeId}"} \
          --arg title ${lib.escapeShellArg song.title} \
          '{song_url: $url, song_title: $title, song_added_by: "Pikaraoke"}' |
          /usr/bin/curl --silent --show-error --fail \
            --header 'Content-Type: application/json' --data @- ${baseUrl}/download
        echo
      fi
    '') cfg.songs}
  '';

  openSplash = pkgs.writeShellScript "pikaraoke-splash" ''
    ${waitForServer "/splash"}
    exec /usr/bin/open -a ${lib.escapeShellArg cfg.splash.browser} ${baseUrl}/splash
  '';

  agent = program: extra: {
    enable = true;
    config = {
      ProgramArguments = [ "${program}" ];
      RunAtLoad = true;
      StandardOutPath = logFile;
      StandardErrorPath = logFile;
    }
    // extra;
  };
in
{
  options.services.pikaraoke = {
    enable = lib.mkEnableOption "PiKaraoke, a karaoke server whose songs come from YouTube";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage (pkgDir + "/package.nix") {
        yt-dlp = pkgs.callPackage (pkgDir + "/yt-dlp.nix") { };
      };
      defaultText = lib.literalExpression ''
        pkgs.callPackage ./Common/packages/pikaraoke/package.nix {
          yt-dlp = pkgs.callPackage ./Common/packages/pikaraoke/yt-dlp.nix { };
        }
      '';
      example = lib.literalExpression ''
        pkgs.callPackage ./Common/packages/pikaraoke/package.nix {
          inherit (pkgs-unstable) yt-dlp;
        }
      '';
      description = ''
        PiKaraoke package. YouTube regularly breaks older yt-dlp releases, so
        overriding `yt-dlp` with a newer one is the usual fix for failing
        searches or downloads.
      '';
    };

    songsDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/pikaraoke-songs";
      defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/pikaraoke-songs"'';
      example = "/Volumes/Karaoke/songs";
      description = ''
        Where downloaded and uploaded songs are stored and scanned from.
        Settings and the song database stay in PiKaraoke's own `~/.pikaraoke`.
      '';
    };

    songs = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            title = lib.mkOption {
              type = lib.types.str;
              example = "Jamie Paige - BIRDBRAIN";
              description = "Title shown while the song downloads.";
            };
            youtubeId = lib.mkOption {
              type = lib.types.strMatching "[A-Za-z0-9_-]{11}";
              example = "QCO-vmqdFE0";
              description = "ID of the YouTube video, the `v=` part of its URL.";
            };
          };
        }
      );
      default = [ ];
      description = ''
        Songs the library should always contain. Missing ones are downloaded
        at login and after each switch. Removing a song here does not delete
        it from the library.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 5555;
      description = "HTTP port for the web UI and splash screen.";
    };

    url = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://MacBook14M1Max.local:5555";
      description = ''
        URL shown on the splash screen and in its QR code. PiKaraoke uses the
        Mac's LAN IP address when this is null.
      '';
    };

    adminPasswordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/Users/jslee/.config/pikaraoke/admin-password";
      description = ''
        File holding the web UI admin password, which guards playback
        controls, song editing and shutdown. It is read when the server
        starts rather than copied into the Nix store. With no password,
        everyone on the network is an admin.
      '';
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "--high-quality"
        "--normalize-audio"
        "--splash-delay=5"
        "--hide-overlay"
      ];
      description = ''
        Extra `pikaraoke` command-line arguments; see `pikaraoke --help`.
        Preference flags are written to config.ini when passed, so removing one
        here does not reset it.
      '';
    };

    splash = {
      openAtLogin = lib.mkEnableOption ''
        opening the splash screen, where songs play, at login. Worth it on a
        Mac dedicated to karaoke; otherwise open
        `http://127.0.0.1:<port>/splash` when it's time to sing
      '';

      browser = lib.mkOption {
        type = lib.types.str;
        default = "Safari";
        description = "macOS application the splash screen is opened in.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    launchd.agents = {
      # KeepAlive brings the server back after the web UI's "Quit".
      pikaraoke = agent startServer { KeepAlive = true; };
      pikaraoke-songs = lib.mkIf (cfg.songs != [ ]) (agent syncSongs { });
      pikaraoke-splash = lib.mkIf cfg.splash.openAtLogin (agent openSplash { });
    };
  };
}
