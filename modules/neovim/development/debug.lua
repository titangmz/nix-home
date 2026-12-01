-- Source navigation must never replace a debugger or terminal pane's buffer.
local M = {}
local api = vim.api

local function source_window(win)
  local buf = api.nvim_win_get_buf(win)
  return api.nvim_win_get_config(win).relative == "" and not vim.wo[win].winfixbuf
    and vim.bo[buf].buftype == "" and vim.bo[buf].filetype ~= "neo-tree"
end

function M.window(bufnr)
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    if source_window(win) and api.nvim_win_get_buf(win) == bufnr then return win end
  end
  local main = require("workspace").main()
  if source_window(main) then return main end
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    if source_window(win) then return win end
  end
  -- All existing windows are protected: give the source its own window.
  local win = api.nvim_open_win(bufnr, false, { split = "right" })
  vim.wo[win].winfixbuf = false
  return win
end

function M.jump(bufnr, line, column)
  local in_repl = vim.bo.filetype == "dap-repl"
  local win = M.window(bufnr)
  api.nvim_win_set_buf(win, bufnr)
  if not in_repl then api.nvim_set_current_win(win) end
  api.nvim_win_set_cursor(win, { line, math.max(0, column - 1) })
  api.nvim_win_call(win, function() vim.cmd("normal! zv") end)
end

function M.setup()
  require("dap").defaults.fallback.switchbuf = M.jump
end

return M
