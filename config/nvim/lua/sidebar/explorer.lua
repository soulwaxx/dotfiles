local M = {}

function M.state()
  return require("neo-tree.sources.manager").get_state("filesystem")
end

local function path(s)
  return s.tree:get_node().path
end
local function folder(s)
  local p = path(s)
  return vim.fn.isdirectory(p) == 1 and p or vim.fs.dirname(p)
end

local function left(s)
  local node = s.tree:get_node()
  if not node or not node:get_parent_id() then
    return
  end
  if node.type == "directory" and node:is_expanded() then
    s.commands.open(s)
  else
    require("neo-tree.ui.renderer").focus_node(s, node:get_parent_id())
  end
end

local function right(s)
  local node = s.tree:get_node()
  if not node then
    return
  end
  if node.type == "directory" and node:is_expanded() then
    local child = node:get_child_ids()[1]
    if child then
      require("neo-tree.ui.renderer").focus_node(s, child)
    end
  else
    s.commands.open(s)
  end
end

-- Use one action list for the native popup and Neo-tree's keyboard help.
local menu = {
  { "Open to side", "s", "open_vsplit" },
  {
    "Find in folder",
    "g/",
    function(s)
      require("workspace").pick("grep", "Folder", folder(s))
    end,
  },
  { "New file", "a", "add" },
  { "New folder", "A", "add_directory" },
  { "Rename", "r", "rename" },
  { "Duplicate", "c", "copy" },
  { "Cut", "x", "cut_to_clipboard" },
  { "Copy", "y", "copy_to_clipboard" },
  { "Paste", "p", "paste_from_clipboard" },
  { "Move to Trash", "T", "trash" },
  {
    "Copy path",
    "gy",
    function(s)
      vim.fn.setreg("+", path(s))
    end,
  },
  {
    "Copy relative path",
    "gY",
    function(s)
      vim.fn.setreg("+", vim.fs.relpath(s.path, path(s)) or path(s))
    end,
  },
  {
    "Terminal here",
    "gt",
    function(s)
      Snacks.terminal(nil, { cwd = folder(s) })
    end,
  },
}
if vim.fn.has("mac") == 1 then
  table.insert(menu, {
    "Reveal in Finder",
    "gF",
    function(s)
      vim.system({ "open", "-R", path(s) })
    end,
  })
end

function M.execute(action)
  local s = M.state()
  if not s.tree or not s.tree:get_node() then
    return
  end
  if type(action) == "string" then
    action = s.commands[action]
  end
  action(s)
end

function M.choose(i)
  M.execute(menu[i][3])
end
function M.popup()
  vim.cmd("popup SidebarFiles")
end

function M.mappings()
  local keys = {
    h = { left, desc = "Collapse or go to parent" },
    l = { right, desc = "Expand, enter or open" },
    I = "toggle_hidden",
    d = "none", -- only offer trash, never permanent deletion
    ["<2-LeftMouse>"] = "none",
    ["<C-v>"] = "open_vsplit",
    ["<C-s>"] = "open_split",
    ["<F2>"] = { M.popup, desc = "File actions" },
    za = {
      function()
        require("edgy").get_win():toggle()
      end,
      desc = "Collapse Explorer",
    },
    q = {
      function()
        require("sidebar").close()
      end,
      desc = "Close sidebar",
    },
  }
  keys.H, keys.L = keys.h, keys.l
  for i, item in ipairs(menu) do
    local label, key, action = unpack(item)
    keys[key] = { action, desc = label }
    vim.cmd(
      ("nnoremenu SidebarFiles.%s<Tab>%s <Cmd>lua require('sidebar.explorer').choose(%d)<CR>"):format(
        label:gsub(" ", "\\ "),
        key,
        i
      )
    )
  end
  return keys
end

return M
