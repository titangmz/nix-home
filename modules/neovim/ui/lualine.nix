let
  # Secondary sections disappear first on narrow windows.
  wide = columns: { __raw = "function() return vim.o.columns >= ${toString columns} end"; };
in
{
  # The register is still set while RecordingLeave runs, so redraw after it.
  programs.nixvim.autoCmd = [
    {
      event = [
        "RecordingEnter"
        "RecordingLeave"
      ];
      callback.__raw = "function() vim.schedule(function() require('lualine').refresh() end) end";
    }
  ];
  programs.nixvim.plugins.lualine = {
    enable = true;
    settings = {
      options = {
        theme = "catppuccin-nvim";
        globalstatus = true;
        component_separators = "";
        section_separators = "";
      };
      extensions = [
        "neo-tree"
        "oil"
        "toggleterm"
        "trouble"
      ];
      sections = {
        lualine_a = [
          "mode"
          # Nothing else says a macro is being recorded, and which-key stays
          # hidden until it stops.
          {
            __unkeyed-1.__raw = "function() return 'recording @' .. vim.fn.reg_recording() end";
            cond.__raw = "function() return vim.fn.reg_recording() ~= '' end";
          }
        ];
        lualine_b = [
          {
            __unkeyed-1 = "branch";
            cond = wide 70;
          }
        ];
        lualine_c = [
          {
            __unkeyed-1.__raw = "function() return require('workspace').project_name() end";
            cond = wide 100;
          }
          {
            __unkeyed-1 = "buffers";
            mode = 0;
            show_filename_only = true;
            show_modified_status = true;
            max_length.__raw = "function() return math.floor(vim.o.columns * 0.5) end";
            symbols = {
              modified = " ●";
              alternate_file = "";
              directory = "";
            };
            buffers_color = {
              active = "StatusBufferActive";
              inactive = "StatusBufferInactive";
            };
          }
        ];
        lualine_x = [
          "diagnostics"
          {
            __unkeyed-1.__raw = "function() local clients = vim.lsp.get_clients({ bufnr = 0 }); return clients[1] and clients[1].name or '' end";
            cond = wide 100;
          }
        ];
        lualine_y = [
          {
            __unkeyed-1.__raw = "function() return require('workspace').label() end";
            cond = wide 80;
          }
        ];
        lualine_z = [ "location" ];
      };
    };
  };
}
