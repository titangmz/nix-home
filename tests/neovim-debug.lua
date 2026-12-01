-- Exercise real adapter stops independently of the editor layout smoke tests.
local function check()
  local web = vim.fn.tempname()
  vim.fn.mkdir(web .. "/src", "p")
  vim.fn.writefile({ '{ "type": "module" }' }, web .. "/package.json")
  vim.cmd.cd(vim.fn.fnameescape(web))
  local ts = require("workspace.ts")
  -- Debug bundler-style TypeScript through the real adapter: extensionless
  -- imports and parameter properties must work, and maps must stop in the source.
  io.stderr:write("neovim: TypeScript debugger\n")
  vim.fn.writefile({ 'import { Counter } from "./counter";',
    'const counter = new Counter(5);', 'const total = await counter.get();',
    '(await import("node:fs")).writeFileSync(' .. vim.json.encode(web .. "/debug-done") .. ', String(total));' },
    web .. "/src/debug.ts")
  vim.fn.writefile({ 'export class Counter {', '  constructor(private readonly value: number) {}',
    '  async get() {', '    return this.value;', '  }', '}' }, web .. "/src/counter.ts")
  local dap = require("dap")
  dap.set_log_level("DEBUG")
  local stopped, terminated = 0, false
  dap.listeners.after.event_stopped.smoke = function() stopped = stopped + 1 end
  dap.listeners.after.event_terminated.smoke = function() terminated = true end
  vim.cmd.edit(vim.fn.fnameescape(web .. "/src/counter.ts"))
  vim.api.nvim_win_set_cursor(0, { 4, 4 })
  dap.toggle_breakpoint()
  vim.cmd.edit(vim.fn.fnameescape(web .. "/src/debug.ts"))
  -- The first executable line must stop before any await yields to the adapter.
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  dap.toggle_breakpoint()
  local source = require("workspace").main()
  local panels = {}
  -- Reproduce the first-stop failure: current and alternate windows both
  -- protect their buffers, as dap-view's views and console do.
  dap.listeners.before.event_stopped.smoke = function()
    if #panels == 0 then
      for _ = 1, 2 do
        local buf = vim.api.nvim_create_buf(false, true)
        local win = vim.api.nvim_open_win(buf, true, { split = "below" })
        vim.wo[win].winfixbuf = true
        panels[#panels + 1] = { win = win, buf = buf }
      end
    else
      for _, panel in ipairs(panels) do vim.api.nvim_set_current_win(panel.win) end
    end
  end
  assert(ts.debug(), "TypeScript debugging did not start")
  for index, expected in ipairs({ { "debug.ts", 2 }, { "counter.ts", 4 } }) do
    assert(vim.wait(30000, function()
      local session = dap.session()
      local frame = session and session.current_frame
      return terminated or (stopped >= index and frame
        and frame.source.path == web .. "/src/" .. expected[1] and frame.line == expected[2])
    end, 20), "TypeScript debugger never stopped at " .. expected[1])
    local session = dap.session()
    local frame = session and session.current_frame
    assert(stopped == index and frame and frame.source.path == web .. "/src/" .. expected[1] and frame.line == expected[2],
      "TypeScript breakpoint did not resolve to its source: " .. vim.inspect(frame))
    assert(vim.api.nvim_win_get_buf(source) == vim.fn.bufnr(frame.source.path)
      and vim.api.nvim_win_get_cursor(source)[1] == frame.line, "Breakpoint did not update the source window: "
      .. vim.inspect({ source = source, main = require("workspace").main(),
        path = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(source)),
        cursor = vim.api.nvim_win_get_cursor(source), frame = frame }))
    for _, panel in ipairs(panels) do
      assert(vim.wo[panel.win].winfixbuf and vim.api.nvim_win_get_buf(panel.win) == panel.buf,
        "Debugger navigation replaced a protected pane")
    end
    dap.continue()
  end
  assert(vim.wait(15000, function() return terminated and dap.session() == nil end, 20),
    "TypeScript debug session did not finish")
  assert(vim.fn.filereadable(web .. "/debug-done") == 1
    and vim.fn.readfile(web .. "/debug-done")[1] == "5", "TypeScript debug target did not finish its work")
  dap.clear_breakpoints()
  dap.listeners.after.event_stopped.smoke = nil
  dap.listeners.after.event_terminated.smoke = nil
  dap.listeners.before.event_stopped.smoke = nil
  -- Source links from dap-view also reuse the code pane for unopened files.
  vim.fn.writefile({ "export const value = 1;" }, web .. "/src/other.ts")
  local other = vim.fn.bufadd(web .. "/src/other.ts")
  local select_window = require("dap-view.setup").config.switchbuf
  vim.api.nvim_set_current_win(panels[2].win)
  assert(select_window(other) == source, "A debugger source link chose a protected window")
  -- With no replaceable source window left, create one without unlocking panes.
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do vim.wo[win].winfixbuf = true end
  local new = require("workspace.debug").window(other)
  assert(not vim.wo[new].winfixbuf and vim.api.nvim_win_get_buf(new) == other,
    "No source window was created when every existing window was protected")
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n" .. vim.fn.execute("messages") .. "\n")
  local log = vim.fn.stdpath("cache") .. "/dap.log"
  if vim.fn.filereadable(log) == 1 then io.stderr:write(table.concat(vim.fn.readfile(log), "\n") .. "\n") end
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
