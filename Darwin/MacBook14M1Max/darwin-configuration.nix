{ pkgs, username, ... }:

{
  nixpkgs.hostPlatform = "aarch64-darwin";
  imports = [ ../common-configuration.nix ];
  environment.systemPackages = [ pkgs.home-manager ];
  system.primaryUser = username;
  users.users.${username} = {
    home = /Users/${username};
  };

  homebrew = {
    enable = true;
    taps = [ "railwaycat/emacsmacport" ];
    brews = [
      {
        name = "railwaycat/emacsmacport/emacs-mac@30exp";
        args = [
          "with-imagemagick"
          "with-mac-metal"
          "with-starter"
          "with-emacs-big-sur-icon"
          "with-xwidgets"
          "with-unlimited-select"
        ];
      }
      "mpv"
      "tty-clock"
    ];
    casks = [
      "android-file-transfer"
      "anki"
      "appcleaner"
      "balenaetcher"
      "basictex"
      "betterdisplay"
      "cave-story"
      "firefox"
      "ghostty"
      "hammerspoon"
      "keymapp"
      "macskk"
      "netnewswire"
      "proton-pass"
      "protonvpn"
      "syncthing-app"
      "utm"
      "vlc"
      "yes24-ebook"
    ];
    masApps = {
      "AdGuard for Safari" = 1440147259;
      "KakaoTalk" = 869223134;
      "Marked 2 - Markdown Preview" = 890031187;
    };
  };
}
