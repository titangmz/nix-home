{
  imports = [
    ./telescope.nix
    ./neo-tree.nix
    ./oil.nix
    ./grug-far.nix
    ./flash.nix
  ];
  programs.nixvim = {
    extraFiles."lua/workspace/rename.lua".source = ./rename.lua;
    plugins.trouble.enable = true;
    keymaps = [
      {
        mode = "n";
        key = "<leader>xx";
        action = "<cmd>Trouble diagnostics toggle<CR>";
        options = {
          silent = true;
          desc = "Toggle workspace diagnostics";
        };
      }
    ];
  };
}
