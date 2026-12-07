{ config, nixpkgs-unstable, pkgs, ... }:

{
  nixpkgs = {
    config = {
      allowUnfree = true;
      allowUnfreePredicate = (_: true);
    };
  };

  imports = [ ./programs/zsh.nix ./programs/fliqlo.nix ];

  home.stateVersion = "26.05";

  home.sessionVariables = {
    EDITOR = "nvim";
    CLICOLOR = 1;
    LC_ALL = "en_US.UTF-8";
    LANG = "en_US.UTF-8";
    LANGUAGE = "en_US.UTF-8";
  };

  home.sessionPath = [ "$HOME/.cargo/bin" ];

  # Lets this machine resolve TERM=xterm-ghostty when sshed into from Ghostty.
  home.packages = [ pkgs.ghostty-bin.terminfo ];

  # Hammerspoon (Lua 5.4) searches this directory before ~/.luarocks, so
  # FennelMachine's `require("fennel")` gets the Nix-pinned compiler instead of
  # whatever stale copy luarocks left behind.
  home.file.".local/share/hammerspoon/site/fennel.lua".source =
    "${pkgs.lua54Packages.fennel}/share/lua/5.4/fennel.lua";

  programs = {
    home-manager = { enable = true; };
    direnv = 
      let unstable = import nixpkgs-unstable {
        system = pkgs.stdenv.hostPlatform.system;
      };
    in {
      enable = true;
      enableZshIntegration = true;
      enableBashIntegration = true;
      nix-direnv = { enable = true; };
      # package = unstable.direnv;
    };
  };

  fonts = { fontconfig.enable = true; };

  # MacVim's counterpart to Emacs spacious-padding (:internal-border-width 15).
  targets.darwin.defaults."org.vim.MacVim" = {
    MMTextInsetLeft = 15;
    MMTextInsetRight = 15;
    MMTextInsetTop = 15;
    MMTextInsetBottom = 15;
  };
}
