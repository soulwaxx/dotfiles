local M = {}
local api, fn = vim.api, vim.fn
local editors = require("sidebar.editors")
local explorer = require("sidebar.explorer")
local width = 36

function M.tree()
  if not package.loaded["neo-tree"] then
    return
  end
  local s = explorer.state()
  if s.winid and api.nvim_win_is_valid(s.winid) then
    return s
  end
end

function M.show(dir)
  vim.t.sidebar_root = dir or vim.t.sidebar_root or require("workspace").root()
  local origin = api.nvim_get_current_win()
  -- Neo-tree's `show` restores focus after its async scan, potentially
  -- stealing focus back from a split just opened by the picker. Restore it now.
  require("neo-tree.command").execute({
    source = "filesystem",
    action = "focus",
    dir = vim.t.sidebar_root,
    position = "left",
  })
  if api.nvim_win_is_valid(origin) then
    api.nvim_set_current_win(origin)
  end
end

function M.close()
  require("edgy").goto_main()
  require("neo-tree.command").execute({ source = "filesystem", action = "close" })
  local win = editors.win()
  if win ~= -1 then
    api.nvim_win_close(win, false)
  end
end

function M.toggle()
  if M.tree() then
    M.close()
  else
    M.show()
  end
end

function M.focus()
  if not M.tree() then
    M.show()
  end
  local win = M.tree().winid
  local view = require("edgy").get_win(win)
  if view then
    view:focus()
  else
    api.nvim_set_current_win(win)
  end
end

local actions =
  { editors.save_all, editors.close_all, "add", "add_directory", "refresh", "close_all_nodes", "toggle_hidden" }
function M.click(i, _, button)
  if button ~= "l" then
    return
  end
  vim.schedule(function()
    local action = actions[i]
    if type(action) == "function" then
      return action()
    end
    M.focus()
    explorer.execute(action)
  end)
end

local function button(i, label)
  return ("%%%d@v:lua.require'sidebar'.click@ %s %%T"):format(i, label)
end

function M.layout()
  return {
    animate = { enabled = false },
    close_when_all_hidden = false,
    options = { left = {
      size = function()
        return width
      end,
    } },
    left = {
      {
        ft = "open-editors",
        -- One extra line for the winbar; never evict buffers to fit the list.
        size = {
          height = function()
            return 1 + math.max(1, math.min(editors.count(), 9, vim.o.lines - 10))
          end,
        },
        title = function()
          return "OPEN EDITORS  " .. editors.count() .. "%T%=" .. button(1, "󰆓") .. button(2, "×")
        end,
      },
      {
        ft = "neo-tree",
        title = "EXPLORER%T%="
          .. button(3, "+")
          .. button(4, "󰉗")
          .. button(5, "↻")
          .. button(6, "⇤")
          .. button(7, "◉"),
      },
    },
  }
end

-- Mouse mappings run in the previously focused buffer. Route by the clicked
-- window instead, leaving winbars, bufferline and Git gutter clicks alone.
local dragging = false
function M.mouse(m, key)
  local win = editors.win()
  if win == -1 then
    return false
  end
  local left = key == "<LeftMouse>"
  if left and m.screencol == api.nvim_win_get_width(win) + 1 and m.screenrow > 1 and m.screenrow < vim.o.lines - 1 then
    dragging = true
    return true
  end
  if m.winid == 0 or m.line == 0 or m.wincol > api.nvim_win_get_width(m.winid) then
    return false
  end
  local row = m.winid == win
  if not row and vim.bo[api.nvim_win_get_buf(m.winid)].filetype ~= "neo-tree" then
    return false
  end
  if m.line > api.nvim_buf_line_count(api.nvim_win_get_buf(m.winid)) then
    return true
  end
  vim.schedule(function()
    if not api.nvim_win_is_valid(m.winid) then
      return
    end
    api.nvim_set_current_win(m.winid)
    api.nvim_win_set_cursor(m.winid, { m.line, 0 })
    if row then
      if left then
        editors.select(m.wincol >= api.nvim_win_get_width(win) - 1)
      end
    elseif left then
      explorer.execute("open")
    else
      explorer.popup()
    end
  end)
  return true
end

function M.setup()
  -- Edgy reapplies Normal:EdgyNormal whenever a sidebar window gains focus.
  local function colors()
    api.nvim_set_hl(0, "EdgyNormal", { link = "Normal" })
  end
  colors()
  api.nvim_create_autocmd("ColorScheme", { callback = colors })
  -- Neo-tree handles directory arguments. Leave bare nvim, stdin and
  -- non-interactive callers (including headless formatters) alone.
  api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      if #api.nvim_list_uis() == 0 or fn.argc() == 0 or fn.argv(0) == "-" then
        return
      end
      local path = fn.fnamemodify(fn.argv(0), ":p")
      if fn.isdirectory(path) == 1 then
        require("workspace").start(path)
        vim.t.sidebar_starting = true
      elseif vim.bo.buftype == "" and not vim.o.diff then
        local root = vim.fs.relpath(fn.getcwd(), path) and fn.getcwd() or vim.fs.dirname(path)
        require("workspace").start(root)
        vim.schedule(function()
          M.show(root)
        end)
      end
    end,
  })
  vim.keymap.set("n", "<RightMouse>", function()
    return M.mouse(fn.getmousepos(), "<RightMouse>") and "" or "<RightMouse>"
  end, { expr = true })
  -- A plain :vertical resize is undone on Edgy's next layout pass.
  for _, key in ipairs({ "<LeftDrag>", "<LeftRelease>" }) do
    vim.keymap.set("n", key, function()
      if not dragging then
        return key
      end
      width = math.max(29, math.min(fn.getmousepos().screencol - 1, math.floor(vim.o.columns * 0.6)))
      if key == "<LeftRelease>" then
        dragging = false
      end
      vim.schedule(function()
        require("edgy.layout").update()
      end)
      return ""
    end, { expr = true })
  end
end

return M
