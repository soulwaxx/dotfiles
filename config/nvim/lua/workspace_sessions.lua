local M = {}
local api, fn = vim.api, vim.fn
local session = require("auto-session")
local lib = require("auto-session.lib")
local workspace = require("workspace")
local sidebar = require("sidebar")
local active, layout

-- Auto-session saves metadata in <name>x.vim. End every directory key in
-- a slash so sibling directories such as app and appx cannot collide.
local function key(dir)
  return dir .. "/"
end

local function path(dir)
  return session.get_root_dir() .. lib.escape_session_name(key(dir)) .. ".vim"
end

local function save()
  if not active then
    return true
  end
  local tree = sidebar.tree()
  layout = { visible = tree ~= nil }
  if tree then
    layout.root = tree.path
    if tree.tree then
      layout.expanded = require("neo-tree.ui.renderer").get_expanded_nodes(tree.tree)
    end
    sidebar.close()
  end
  -- Avoid serializing plugin windows or changing the workspace when :cd
  -- has been used. Without curdir, :mksession records absolute file names.
  local previous = vim.o.sessionoptions
  vim.o.sessionoptions = "buffers,tabpages,winsize,skiprtp,folds"
  local ok, saved = pcall(session.save_session, key(active), { show_message = false })
  vim.o.sessionoptions = previous
  if not ok or not saved then
    vim.notify("Workspace save failed: " .. tostring(saved), vim.log.levels.ERROR)
    if tree then
      sidebar.show(layout.root)
    end
    return false
  end
  return true
end

local function confirm_switch()
  local dirty = {}
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local bo = vim.bo[buf]
    if
      bo.buftype == "terminal"
      and vim.b[buf].terminal_job_id
      and fn.jobwait({ vim.b[buf].terminal_job_id }, 0)[1] == -1
    then
      vim.notify("Close running terminals before switching workspaces", vim.log.levels.WARN)
      return false
    end
    if bo.modified then
      table.insert(dirty, buf)
    end
  end
  return require("sidebar.editors").confirm_close(dirty) ~= nil
end

local function restore_layout(dir)
  vim.t.sidebar_root = nil
  -- A branch change can leave :mksession pointing at files that no longer exist.
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local name = api.nvim_buf_get_name(buf)
    if
      vim.bo[buf].buflisted
      and vim.bo[buf].buftype == ""
      and not vim.bo[buf].modified
      and name ~= ""
      and fn.filereadable(name) == 0
    then
      Snacks.bufdelete(buf)
    end
  end
  if not layout.visible then
    return
  end
  local root = layout.root and fn.isdirectory(layout.root) == 1 and layout.root or dir
  if layout.expanded then
    -- Neo-tree consumes this one-shot list during its next filesystem scan.
    local state = require("sidebar.explorer").state()
    state.force_open_folders = vim.tbl_filter(function(p)
      return fn.isdirectory(p) == 1
    end, layout.expanded)
  end
  sidebar.show(root)
end

function M.restore(dir, startup)
  dir = dir or workspace.root()
  if fn.isdirectory(dir) == 0 or fn.filereadable(path(dir)) == 0 then
    vim.notify("No saved workspace: " .. dir, vim.log.levels.WARN)
    return false
  end
  if not confirm_switch() then
    return false
  end
  if active ~= dir and not save() then
    return false
  end
  if sidebar.tree() then
    sidebar.close()
  end
  active = nil
  layout = { visible = true }
  if not startup then
    vim.cmd.cd(dir)
  end
  workspace.start(dir)
  -- Auto-session wipes buffers before sourcing the session. Never auto-save
  -- a partially restored layout over the last good session.
  if not session.restore_session(key(dir), { show_message = false }) then
    return false
  end
  active = dir
  restore_layout(dir)
  return true
end

-- Decide before Neo-tree starts a directory scan. Otherwise a late scan
-- can reopen a sidebar that the restored workspace intentionally hid.
function M.launch(arg)
  if fn.argc() ~= 1 or vim.o.diff or vim.env.NVIM or vim.g.in_pager_mode or #api.nvim_list_uis() == 0 then
    return false
  end
  local dir = vim.fs.normalize(fn.fnamemodify(arg, ":p"))
  if vim.g.workspace_fresh == 1 then
    return false
  end
  if fn.filereadable(path(dir)) == 0 then
    active = dir
    return false
  end
  api.nvim_create_autocmd(
    "VimEnter",
    {
      once = true,
      callback = vim.schedule_wrap(function()
        vim.t.sidebar_starting = nil
        M.restore(dir, true)
      end),
    }
  )
  return true
end

function M.recent(last)
  local items = {}
  for _, entry in ipairs(lib.get_session_list(session.get_root_dir())) do
    local dir = vim.fs.normalize(entry.session_name)
    if fn.isdirectory(dir) == 1 and dir ~= active then
      if last then
        return M.restore(dir)
      end
      table.insert(items, { text = fn.fnamemodify(dir, ":~"), dir = dir })
    end
  end
  if #items == 0 then
    return vim.notify("No other saved workspaces")
  end
  Snacks.picker.pick({
    source = "workspace_sessions",
    title = "Recent Workspaces",
    items = items,
    preview = "none",
    format = "text",
    confirm = function(p, item)
      p:close()
      if item then
        vim.schedule(function()
          M.restore(item.dir)
        end)
      end
    end,
  })
end

function M.setup()
  local base = fn.stdpath("state") .. "/workspaces/"
  -- Drive the lifecycle explicitly. A directory argument need not be cwd,
  -- and bare Neovim and one-off file edits must never own a session.
  fn.mkdir(base .. "sessions", "p", 448) -- 0700: sessions are sourced as Vimscript
  session.setup({
    enabled = false,
    legacy_cmds = false,
    root_dir = base .. "sessions/",
    session_lens = { session_control = { control_dir = base } },
    save_extra_data = function()
      return vim.json.encode(layout)
    end,
    restore_extra_data = function(_, data)
      layout = vim.json.decode(data)
    end,
  })
  -- The raw command bypasses the confirmation above and uses :%bw!.
  api.nvim_del_user_command("AutoSession")
  api.nvim_create_autocmd("VimLeavePre", {
    nested = true,
    callback = function()
      save()
    end,
  })
  vim.keymap.set("n", "<leader>qs", function()
    M.restore()
  end, { desc = "Restore workspace" })
  vim.keymap.set("n", "<leader>qS", function()
    M.recent()
  end, { desc = "Recent workspaces" })
  vim.keymap.set("n", "<leader>ql", function()
    M.recent(true)
  end, { desc = "Restore last workspace" })
  vim.keymap.set("n", "<leader>qd", function()
    active = nil
    vim.notify("Workspace saving disabled")
  end, { desc = "Don't save workspace" })
end

return M
