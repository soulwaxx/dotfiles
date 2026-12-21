-- Run: nvim --headless -u NONE -i NONE -c 'luafile tests/nvim-yazi.lua'
local ok, err = xpcall(function()
  local spec = dofile("config/nvim/lua/plugins/yazi.lua")
  assert(spec.opts.open_for_directories == false)
  local mapping = assert(spec.keys[1])
  assert(mapping[1] == "<leader>fy" and mapping.mode == "n")
  local actual
  package.loaded.yazi = { yazi = function(...) actual = { n = select("#", ...), ... } end }
  local cwd = vim.fn.getcwd()
  local file = cwd .. "/file with spaces.txt"
  vim.api.nvim_buf_set_name(0, file)
  mapping[2]()
  assert(actual.n == 2 and actual[1] == nil and actual[2] == file, "named file")
  vim.bo.buftype = "nofile"
  mapping[2]()
  assert(actual[2] == cwd, "special buffer should use cwd")
  vim.cmd("enew!")
  mapping[2]()
  assert(actual[2] == cwd, "unnamed buffer should use cwd")
  vim.cmd("copen")
  local qf = vim.api.nvim_get_current_win()
  assert(vim.bo.buftype == "quickfix")
  actual = nil
  mapping[2]()
  assert(actual[2] == cwd and vim.bo.buftype ~= "quickfix", "quickfix must not override cwd")
  assert(vim.api.nvim_win_is_valid(qf), "keep quickfix open")
  print("PASS: Yazi mapping file and cwd")
end, debug.traceback)
if not ok then
  vim.api.nvim_err_writeln(err)
  vim.cmd("cquit 1")
else
  vim.cmd("qa!")
end
