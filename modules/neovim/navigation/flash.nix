let
  map = mode: {
    inherit mode;
    key = "s";
    action = "<cmd>lua require('flash').jump()<CR>";
    options = {
      silent = true;
      desc = "Jump to text on screen";
    };
  };
in
{
  programs.nixvim = {
    plugins.flash = {
      enable = true;
      # Only the jump key; f, t, and / keep their stock behaviour.
      settings.modes = {
        char.enabled = false;
        search.enabled = false;
      };
    };
    # Not in operator-pending mode: ds, cs, and ys belong to surround.
    keymaps = [
      (map "n")
      (map "x")
    ];
  };
}
