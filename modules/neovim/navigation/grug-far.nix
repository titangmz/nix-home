let
  map = mode: key: options: desc: {
    inherit mode key;
    action = "<cmd>lua require('grug-far').open(${options})<CR>";
    options = {
      silent = true;
      inherit desc;
    };
  };
  # The paths field separates entries with spaces.
  currentFile = "{ prefills = { paths = (vim.fn.expand('%'):gsub(' ', '\\\\ ')) } }";
in
{
  programs.nixvim = {
    plugins.grug-far = {
      enable = true;
      # Unlisted, so the panel is not one of the buffers Tab cycles through.
      settings.transient = true;
    };
    plugins.which-key.settings.spec = [
      {
        __unkeyed-1 = "<leader>s";
        group = "Search and replace";
      }
    ];
    # From Visual mode the selection becomes the search text.
    keymaps = [
      (map "n" "<leader>sr" "" "Replace in project")
      (map "x" "<leader>sr" "" "Replace selection in project")
      (map "n" "<leader>sf" currentFile "Replace in this file")
      (map "x" "<leader>sf" currentFile "Replace selection in this file")
      (map "n" "<leader>sw" "{ prefills = { search = vim.fn.expand('<cword>') } }"
        "Replace word under cursor"
      )
    ];
  };
}
