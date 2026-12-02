-- The server editor lacks the development tooling. Its workspace must still lay out cleanly.
local function check()
  assert(vim.v.errmsg == "", vim.v.errmsg)
  assert(vim.fn.executable("rust-analyzer") == 0, "Development tooling leaked into the server editor")
  local errors = {}
  vim.notify = function(message, level)
    if level == vim.log.levels.ERROR then table.insert(errors, message) end
  end

  local root = vim.fn.tempname() .. " server project"
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "hello" }, root .. "/notes.txt")
  vim.cmd.edit(vim.fn.fnameescape(root .. "/notes.txt"))
  vim.o.columns, vim.o.lines = 200, 50
  require("workspace").layout("main")
  local editor = vim.api.nvim_get_current_win()
  local terminal = require("workspace.terminal")
  terminal.toggle()
  vim.wait(180, function() return false end, 10)
  assert(terminal.popup_open(), "The toggle did not open the shell")
  terminal.toggle()
  vim.wait(180, function() return false end, 10)
  assert(not terminal.popup_open() and vim.api.nvim_get_current_win() == editor, "The toggle did not return to the editor")

  -- Recording a macro hides which-key, so the statusline has to say so.
  local function statusline() return vim.api.nvim_eval_statusline(vim.o.statusline, {}).str end
  vim.cmd("normal! qg")
  assert(vim.wait(2000, function() return statusline():find("recording @g", 1, true) ~= nil end, 10),
    "The statusline hides a macro recording: " .. statusline())
  vim.cmd("normal! q")
  assert(vim.wait(2000, function() return not statusline():find("recording", 1, true) end, 10),
    "The statusline still shows a finished recording")

  -- The jump key: type the start of a word on screen, then its label.
  vim.cmd.enew()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "alpha beta", "gamma delta", "one world", "two words" })
  vim.api.nvim_feedkeys("swoa", "x", false)
  assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), { 3, 4 }), "The jump key did not reach the first match: "
    .. vim.inspect(vim.api.nvim_win_get_cursor(0)))
  vim.cmd("bwipeout!")

  -- Search and replace across the project: every match in every file, on disk.
  vim.fn.writefile({ "hello again, hello" }, root .. "/more notes.txt")
  local panel = require("grug-far").open({ prefills = { search = "hello", replacement = "goodbye" } })
  assert(vim.wait(10000, function() return (panel:get_status_info().stats or {}).matches == 3 end, 20),
    "The search did not find every match: " .. vim.inspect(panel:get_status_info()))
  panel:replace()
  assert(vim.wait(10000, function()
    return vim.fn.readfile(root .. "/notes.txt")[1] == "goodbye"
      and vim.fn.readfile(root .. "/more notes.txt")[1] == "goodbye again, goodbye"
  end, 20), "Replace did not rewrite every match")
  assert(vim.wait(10000, function() return panel:get_status_info().status ~= "progress" end, 20), "Replace never finished")
  panel:close()
  -- The same panel limited to one file, whose name may hold spaces.
  vim.cmd.edit(vim.fn.fnameescape(root .. "/more notes.txt"))
  vim.api.nvim_feedkeys(vim.keycode("<Space>sf"), "x", false)
  panel = require("grug-far").get_instance()
  panel:when_ready(function()
    panel:update_input_values({ search = "goodbye" }, false)
    -- The inputs are filled on the next tick.
    vim.schedule(function() panel:search() end)
  end)
  assert(vim.wait(10000, function() return (panel:get_status_info().stats or {}).matches == 2 end, 20),
    "Replacing in one file searched elsewhere: " .. vim.inspect(panel:get_status_info()))
  panel:close()
  vim.api.nvim_set_current_win(editor)

  assert(#errors == 0, table.concat(errors, "\n"))
  -- The task pane, the Rust keys, and the debugger belong to workstations.
  assert(not pcall(require, "workspace.task"), "The task pane leaked into the server editor")
  assert(not pcall(require, "dap"), "The debugger leaked into the server editor")
  assert(vim.fn.maparg(" rr", "n") == "" and vim.fn.maparg(" to", "n") == "", "Run keys leaked into the server editor")
  assert(vim.v.errmsg == "", vim.v.errmsg)
end

local ok, err = xpcall(check, debug.traceback)
if not ok then io.stderr:write(err .. "\n"); vim.cmd("cquit 1") end
vim.cmd("qa!")
