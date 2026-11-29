# Command-line extras for personal machines. Servers keep the core tools in modules/cli.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    cowsay
    gh
    glab
    lolcat
    rustscan
    tor
    torsocks
  ];
}
