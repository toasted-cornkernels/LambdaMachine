{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.pikaraoke;
  pkgDir = ../../Common/packages/pikaraoke;

  splashUrl = "http://127.0.0.1:${toString cfg.port}/splash";

  serverArgs = [
    # The splash screen is opened by the kiosk below (or any browser on the
    # LAN), so the server never needs a display of its own.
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
    args=()
    if [ -n "''${CREDENTIALS_DIRECTORY:-}" ] && [ -f "$CREDENTIALS_DIRECTORY/admin-password" ]; then
      args+=(--admin-password "$(< "$CREDENTIALS_DIRECTORY/admin-password")")
    fi
    exec ${lib.getExe cfg.package} ${lib.escapeShellArgs serverArgs} "''${args[@]}"
  '';

  kioskBrowser = pkgs.writeShellScript "pikaraoke-kiosk" ''
    until ${lib.getExe pkgs.curl} --silent --fail --output /dev/null ${splashUrl}; do
      sleep 1
    done
    exec ${lib.getExe cfg.kiosk.browser} ${
      lib.escapeShellArgs (
        [
          "--kiosk"
          "--ozone-platform=wayland"
          "--user-data-dir=${cfg.dataDir}/kiosk-browser"
          # Same flags upstream launches its splash screen with.
          "--autoplay-policy=no-user-gesture-required"
          "--no-first-run"
          "--no-default-browser-check"
          "--disable-infobars"
          "--disable-session-crashed-bubble"
          "--disable-translate"
          "--disable-restore-session-state"
          "--check-for-update-interval=31536000"
          "--password-store=basic"
        ]
        ++ cfg.kiosk.extraFlags
        ++ [ splashUrl ]
      )
    }
  '';

  # Asks the running server to download each declared song it does not have
  # yet, so files are named and indexed exactly as for a download from the UI.
  syncSongs = pkgs.writeShellScript "pikaraoke-sync-songs" ''
    set -euo pipefail
    base=http://127.0.0.1:${toString cfg.port}
    until ${lib.getExe pkgs.curl} --silent --fail --output /dev/null "$base/"; do
      sleep 2
    done
    ${lib.concatMapStrings (song: ''
      if [ -n "$(${lib.getExe' pkgs.findutils "find"} ${lib.escapeShellArg cfg.songsDir} \
           -name ${lib.escapeShellArg "*---${song.youtubeId}.*"} \
           ! -name '*.part' ! -name '*.ytdl' -print -quit)" ]; then
        echo ${lib.escapeShellArg "Already have ${song.title}"}
      else
        echo ${lib.escapeShellArg "Downloading ${song.title}"}
        ${lib.getExe pkgs.jq} -n \
          --arg url ${lib.escapeShellArg "https://www.youtube.com/watch?v=${song.youtubeId}"} \
          --arg title ${lib.escapeShellArg song.title} \
          '{song_url: $url, song_title: $title, song_added_by: "Pikaraoke"}' |
          ${lib.getExe pkgs.curl} --silent --show-error --fail \
            --header 'Content-Type: application/json' --data @- "$base/download"
        echo
      fi
    '') cfg.songs}
  '';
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

    user = lib.mkOption {
      type = lib.types.str;
      default = "pikaraoke";
      description = ''
        User that runs the server and, with the kiosk enabled, the splash
        screen session. Sharing it lets microphone passthrough reach the
        kiosk's PipeWire session.
      '';
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "pikaraoke";
      description = "Group for PiKaraoke's state and songs.";
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/pikaraoke";
      description = ''
        Home of the PiKaraoke user. Holds `.pikaraoke/` (config.ini, song
        database, backups) and the kiosk browser profile.
      '';
    };

    songsDir = lib.mkOption {
      type = lib.types.path;
      default = "${cfg.dataDir}/songs";
      defaultText = lib.literalExpression ''"''${config.services.pikaraoke.dataDir}/songs"'';
      example = "/mnt/usb/karaoke";
      description = "Where downloaded and uploaded songs are stored and scanned from.";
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
        by the server at boot and after each rebuild. Removing a song here
        does not delete it from the library.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 5555;
      description = "HTTP port for the web UI and splash screen.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open {option}`services.pikaraoke.port` so phones on the LAN can queue songs.";
    };

    url = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://karaoke.local:5555";
      description = ''
        URL shown on the splash screen and in its QR code. PiKaraoke uses the
        host's LAN IP address when this is null.
      '';
    };

    adminPasswordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = "/run/secrets/pikaraoke-admin-password";
      description = ''
        File holding the web UI admin password, which guards playback
        controls, song editing and shutdown. It is read at service start
        rather than copied into the Nix store. With no password, everyone on
        the network is an admin.
      '';
    };

    allowPowerControl = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Let admins shut down and reboot the machine from the web UI.";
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

    kiosk = {
      enable = lib.mkEnableOption ''
        a full-screen splash screen on the machine's display (for example the
        TV the Pi is plugged into), using Chromium in the cage Wayland kiosk
        on tty1, with audio through PipeWire
      '';

      browser = lib.mkPackageOption pkgs "chromium" { };

      extraFlags = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "--force-device-scale-factor=1.5" ];
        description = "Extra command-line flags for the kiosk browser.";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        users.users = lib.mkIf (cfg.user == "pikaraoke") {
          pikaraoke = {
            isSystemUser = true;
            group = cfg.group;
            home = cfg.dataDir;
            createHome = true;
            extraGroups = [
              "audio"
              "video"
              "render"
              "input"
            ];
          };
        };

        users.groups = lib.mkIf (cfg.group == "pikaraoke") { pikaraoke = { }; };

        systemd.tmpfiles.settings.pikaraoke = {
          ${cfg.dataDir}.d = {
            inherit (cfg) user group;
            mode = "0750";
          };
          ${cfg.songsDir}.d = {
            inherit (cfg) user group;
            mode = "0775";
          };
        };

        systemd.services.pikaraoke = {
          description = "PiKaraoke karaoke server";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          # systemctl for the web UI's shutdown and reboot buttons.
          path = [ config.systemd.package ];
          environment.HOME = cfg.dataDir;
          serviceConfig = {
            ExecStart = startServer;
            User = cfg.user;
            Group = cfg.group;
            WorkingDirectory = cfg.dataDir;
            LoadCredential = lib.optional (
              cfg.adminPasswordFile != null
            ) "admin-password:${cfg.adminPasswordFile}";
            # The web UI's "Quit" exits cleanly, which on a dedicated machine
            # should bring the server straight back.
            Restart = "always";
            RestartSec = 3;
            NoNewPrivileges = true;
            PrivateTmp = true;
            ProtectSystem = "full";
          };
        };

        networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

        systemd.services.pikaraoke-songs = lib.mkIf (cfg.songs != [ ]) {
          description = "Download PiKaraoke's declared songs";
          wantedBy = [ "multi-user.target" ];
          wants = [ "pikaraoke.service" ];
          after = [ "pikaraoke.service" ];
          serviceConfig = {
            Type = "oneshot";
            # Stays active, so a rebuild that changes the song list reruns it.
            RemainAfterExit = true;
            ExecStart = syncSongs;
            User = cfg.user;
            Group = cfg.group;
          };
        };

        security.polkit = lib.mkIf cfg.allowPowerControl {
          enable = true;
          extraConfig = ''
            polkit.addRule(function (action, subject) {
              if (subject.user == "${cfg.user}" && [
                "org.freedesktop.login1.power-off",
                "org.freedesktop.login1.power-off-multiple-sessions",
                "org.freedesktop.login1.reboot",
                "org.freedesktop.login1.reboot-multiple-sessions",
              ].indexOf(action.id) >= 0) {
                return polkit.Result.YES;
              }
            });
          '';
        };
      }

      (lib.mkIf cfg.kiosk.enable {
        services.cage = {
          enable = true;
          inherit (cfg) user;
          program = kioskBrowser;
        };

        # Come back if the browser crashes or is closed.
        systemd.services.cage-tty1.serviceConfig = {
          Restart = "always";
          RestartSec = 3;
        };

        services.pipewire = {
          enable = lib.mkDefault true;
          alsa.enable = lib.mkDefault true;
          pulse.enable = lib.mkDefault true;
        };
        security.rtkit.enable = lib.mkDefault true;

        # Song titles in Japanese, Korean and Chinese.
        fonts.packages = [ pkgs.noto-fonts-cjk-sans ];
      })
    ]
  );
}
