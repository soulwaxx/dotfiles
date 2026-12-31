-- Run with the installed configuration in a fresh process:
-- XDG_STATE_HOME=$(mktemp -d) nvim --headless -i NONE -c 'luafile tests/nvim-sidebar.lua'
local api, fn = vim.api, vim.fn
local dir = fn.tempname()
local function wait(ms)
  coroutine.yield(ms or 150)
end
local function keys(k)
  api.nvim_input(k)
  wait()
end
local function click(row, col)
  for _, event in ipairs({ "press", "release" }) do
    api.nvim_input_mouse("left", event, "", 0, row - 1, col - 1)
  end
  wait()
end
local function check(ok, label)
  assert(ok, label)
  io.stdout:write("PASS: " .. label .. "\n")
end

local test = coroutine.create(function()
  api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })
  local sidebar = require("sidebar")
  local editors = require("sidebar.editors")
  fn.mkdir(dir .. "/dev", "p")
  fn.mkdir(dir .. "/prod", "p")
  dir = vim.uv.fs_realpath(dir)
  vim.cmd.cd(dir)
  for _, file in ipairs({ "dev/main.txt", "prod/main.txt", "notes.txt" }) do
    fn.writefile({ file }, file)
    vim.cmd.badd(file)
  end
  vim.cmd.edit("dev/main.txt")
  local main = api.nvim_get_current_win()
  sidebar.show(dir)
  wait(450)
  local pane = editors.win()
  local function line(n)
    return fn.getbufline(api.nvim_win_get_buf(pane), n)[1]
  end
  local function node()
    return sidebar.tree().tree:get_node()
  end
  check(
    pane ~= -1 and editors.count() == 3 and line(1):find("dev") and line(2):find("prod"),
    "all editors and duplicate names"
  )
  check(api.nvim_get_current_win() == main, "sidebar does not take focus")
  keys("<C-h>")
  check(vim.bo.filetype == "neo-tree", "focus Explorer")
  keys("h")
  check(node().name == "dev", "move to parent")
  keys("H")
  check(not node():is_expanded(), "collapse directory")
  keys("l")
  check(node():is_expanded(), "expand directory")
  keys("L")
  check(node().name == "main.txt", "enter directory")
  keys("l")
  check(api.nvim_get_current_win() == main, "open file in editor")
  keys("<C-h>")
  keys("<C-l>")
  check(api.nvim_get_current_win() == main, "return to editor")
  check(fn.menu_info("SidebarFiles", "n").submenus[1] == "Open to side", "native menu registered")
  local function header()
    return api.nvim_win_get_position(pane)[1] + 1
  end
  local width = api.nvim_win_get_width(pane)
  click(header() + 2, 8)
  check(api.nvim_buf_get_name(0) == dir .. "/prod/main.txt", "single click switches files")
  api.nvim_buf_set_lines(0, 0, -1, false, { "modified" })
  wait()
  check(line(2):find("●"), "dirty indicator")
  local confirm = fn.confirm
  fn.confirm = function()
    return 3
  end
  editors.close_all()
  fn.confirm = confirm
  wait()
  check(vim.bo.modified and editors.count() == 3, "cancel keeps every editor")
  -- A write hook can fail even after the user chose Save. Never start
  -- deleting the other files until every write has succeeded.
  local notify = vim.notify
  local failure
  vim.notify = function(msg)
    failure = msg
  end
  fn.confirm = function()
    return 1
  end
  api.nvim_create_autocmd("BufWritePre", {
    buffer = 0,
    once = true,
    callback = function()
      error("blocked save")
    end,
  })
  editors.close_all()
  fn.confirm, vim.notify = confirm, notify
  wait()
  check(
    failure and failure:find("blocked save") and vim.bo.modified and editors.count() == 3,
    "failed save aborts close"
  )
  click(header(), width - 4)
  check(not vim.bo.modified and fn.readfile("prod/main.txt")[1] == "modified", "header saves edits")
  click(header() + 3, width - 1)
  check(editors.count() == 2, "row close")
  click(header(), 5)
  check(api.nvim_win_get_height(pane) == 1, "collapse editors")
  click(header(), 5)
  check(api.nvim_win_get_height(pane) == 3, "expand editors")
  for _, event in ipairs({ { "press", width }, { "drag", width + 5 }, { "release", width + 5 } }) do
    api.nvim_input_mouse("left", event[1], "", 0, header(), event[2])
    wait(80)
  end
  width = width + 5
  check(api.nvim_win_get_width(pane) == width, "drag right edge")
  for i = 3, 12 do
    vim.cmd.badd("file" .. i .. ".txt")
  end
  wait()
  check(editors.count() == 12 and api.nvim_win_get_height(pane) == 10, "nine rows plus winbar without auto-close")
  api.nvim_set_current_win(pane)
  keys("G")
  check(fn.line("w$") == 12 and fn.line("w0") == 4, "scroll to last editor")
  keys("<C-l>")
  click(header(), width - 1)
  check(editors.count() == 0 and sidebar.tree() and editors.win() == pane, "close all preserves sidebar")
  keys(" e")
  wait(350)
  check(not sidebar.tree() and editors.win() == -1, "hide both panes")
  keys("<C-h>")
  wait()
  check(sidebar.tree() and editors.win() ~= -1, "restore both panes")
end)

local function step()
  local ok, ms = coroutine.resume(test)
  if ok and ms then
    return vim.defer_fn(step, ms)
  end
  if not ok then
    io.stderr:write(debug.traceback(test, ms) .. "\n")
  end
  vim.cmd.cd(vim.fn.expand("~"))
  fn.delete(dir, "rf")
  vim.cmd(ok and "qa!" or "cquit 1")
end
vim.schedule(step)
