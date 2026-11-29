{
  config,
  lib,
  pkgs,
  ...
}:
let
  # `np` in modules/scripts/bin manages this profile; keep the two paths equal.
  profile = "${config.xdg.stateHome}/nix/profiles/personal";
in
{
  # Appended, never prepended: a package installed by hand must not shadow a
  # tool or a launcher entry this repo declares.
  home.sessionVariablesExtra = ''
    export PATH="$PATH''${PATH:+:}${profile}/bin"
  ''
  # Launchers read desktop entries and icons from here. An unset variable
  # means the two standard directories, which must survive the append.
  + lib.optionalString pkgs.stdenv.isLinux ''
    export XDG_DATA_DIRS="''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:${profile}/share"
  '';

  # A shell can inherit Home Manager's session marker with an older PATH (see
  # modules/scripts), so Zsh adds the profile itself. .zshenv runs before
  # compinit, which is when fpath has to hold the profile's completions.
  programs.zsh.envExtra = lib.mkAfter ''
    typeset -U path fpath
    path+=("${profile}/bin")
    fpath+=("${profile}/share/zsh/site-functions")
    export PATH
  '';
}
