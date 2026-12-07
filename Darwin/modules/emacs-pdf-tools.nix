# epdfinfo, the pdf-tools server, built by Nix against Nix's poppler.
#
# Linked to $XDG_DATA_HOME/emacs/epdfinfo, which ELispMachine/init.el uses as
# `pdf-info-epdfinfo-program', so pdf-tools never compiles it (autotools,
# pkg-config and Homebrew poppler are not needed).  When the link is absent,
# pdf-tools falls back to building its own server.
{ pkgs, ... }:

let
  pdf-tools = pkgs.emacsPackages.pdf-tools;
in
{
  xdg.dataFile."emacs/epdfinfo".source =
    "${pdf-tools}/share/emacs/site-lisp/elpa/${pdf-tools.pname}-${pdf-tools.version}/epdfinfo";
}
