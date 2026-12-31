-- The launch directory belongs to the workspace, not a particular tab,
-- Explorer view, Git repository or LSP client.
local M = {}
local root

function M.root()
  return root or vim.fn.getcwd()
end

function M.start(dir)
  root = vim.fs.normalize(dir)
end

local function repository()
  local path
  if vim.bo.filetype == "neo-tree" then
    local tree = require("sidebar.explorer").state().tree
    local node = tree and tree:get_node(vim.fn.line("."))
    path = node and node.path
  elseif vim.bo.filetype == "open-editors" then
    local buf = require("sidebar.editors").selected()
    path = buf and vim.api.nvim_buf_get_name(buf)
  elseif vim.bo.buftype == "" then
    path = vim.api.nvim_buf_get_name(0)
  end
  if path and path ~= "" then
    return Snacks.git.get_root(path)
  end
end

function M.pick(source, scope, dir)
  local workspace = M.root()
  local repo = repository()
  if scope == "Repository" then
    dir = repo
  end
  if not dir then
    scope, dir = "Workspace", workspace
  end
  local function title(label, path)
    local action = source == "files" and "Files" or "Grep"
    return ("%s · %s · %s"):format(action, label, vim.fn.fnamemodify(path, ":~"))
  end
  return Snacks.picker[source]({
    cwd = dir,
    title = title(scope, dir),
    -- LazyVim's Alt-c would otherwise switch to an LSP root without updating
    -- the displayed scope. Resolve the repository before opening the picker.
    actions = {
      toggle_cwd = function(p)
        local use_repo = repo and p:cwd() == workspace
        local target = use_repo and repo or workspace
        p.title = title(use_repo and "Repository" or "Workspace", target)
        p:set_cwd(target)
        p:find()
      end,
    },
  })
end

return M
