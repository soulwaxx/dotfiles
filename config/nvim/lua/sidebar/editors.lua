-- Neo-tree's buffers source groups paths into folders and includes terminals.
-- Keep a flat list of actual editors, including hidden and unloaded files.
local M = {}
local api, fn = vim.api, vim.fn
local ns = api.nvim_create_namespace("open-editors")
local rows, modified = {}, {}

local function files()
  return vim.tbl_filter(function(buf)
    local bo = vim.bo[buf]
    local path = api.nvim_buf_get_name(buf)
    return bo.buflisted and bo.buftype == "" and (path ~= "" or bo.modified) and not path:match("^%a+://")
  end, api.nvim_list_bufs())
end

local function save(list)
  for _, buf in ipairs(list) do
    if vim.bo[buf].modified then
      local ok, err = pcall(api.nvim_buf_call, buf, function()
        if api.nvim_buf_get_name(buf) == "" then
          local path = fn.input("Save as: ", "", "file")
          if path ~= "" then
            vim.cmd.saveas({ args = { path } })
          end
        else
          vim.cmd.write()
        end
      end)
      if not ok then
        vim.notify(tostring(err), vim.log.levels.ERROR)
      end
      if not ok or vim.bo[buf].modified then
        return false
      end
    end
  end
  return true
end

function M.confirm_close(list)
  -- Resolve all edits before deleting anything. Snacks' bulk filter prompts
  -- per buffer, so cancelling midway would still close the other files.
  local dirty = vim.tbl_filter(function(buf)
    return vim.bo[buf].modified
  end, list)
  local discard = false
  if #dirty > 0 then
    local names = vim.tbl_map(function(buf)
      local name = fn.bufname(buf)
      return name == "" and "[Untitled]" or name
    end, dirty)
    local answer = fn.confirm("Save before closing?\n" .. table.concat(names, "\n"), "&Save\n&Discard\n&Cancel", 3)
    if answer == 1 then
      if not save(dirty) then
        return
      end
    elseif answer == 2 then
      discard = true
    else
      return
    end
  end
  return discard and dirty or {}
end

local function close(list)
  local discard = M.confirm_close(list)
  if not discard then
    return
  end
  for _, buf in ipairs(list) do
    Snacks.bufdelete({ buf = buf, force = vim.tbl_contains(discard, buf) })
  end
end

function M.save_all()
  save(files())
end
function M.close_all()
  close(files())
end
function M.close_saved()
  close(vim.tbl_filter(function(b)
    return not vim.bo[b].modified
  end, files()))
end
function M.close_others()
  local list = files()
  local active = vim.t.last_editor
  if not active or not vim.tbl_contains(list, active) then
    return
  end
  close(vim.tbl_filter(function(b)
    return b ~= active
  end, list))
end
function M.count()
  return #rows
end

function M.win()
  return vim.t.editors_buf and fn.bufwinid(vim.t.editors_buf) or -1
end

local function render()
  local win = M.win()
  if win == -1 then
    return
  end
  local pane, width = api.nvim_win_get_buf(win), api.nvim_win_get_width(win)
  local names, count, lines = {}, {}, {}
  rows, modified = files(), {}
  for _, buf in ipairs(rows) do
    local path = api.nvim_buf_get_name(buf)
    local name = path == "" and "[Untitled]" or vim.fs.basename(path)
    names[buf], count[name] = name, (count[name] or 0) + 1
    modified[buf] = vim.bo[buf].modified
  end
  for i, buf in ipairs(rows) do
    local label = names[buf]
    if count[label] > 1 then
      label = label .. "  " .. fn.fnamemodify(api.nvim_buf_get_name(buf), ":.:h")
    end
    label = (modified[buf] and " ● " or "   ") .. fn.strtrans(label)
    label = fn.strcharpart(label, 0, math.max(0, width - 3))
    while fn.strdisplaywidth(label) > width - 2 and label ~= "" do
      label = fn.strcharpart(label, 0, fn.strchars(label) - 1)
    end
    lines[i] = label .. string.rep(" ", math.max(0, width - 2 - fn.strdisplaywidth(label))) .. "× "
  end
  vim.bo[pane].modifiable = true
  api.nvim_buf_set_lines(pane, 0, -1, false, lines)
  vim.bo[pane].modifiable = false
  api.nvim_buf_clear_namespace(pane, ns, 0, -1)
  for i, buf in ipairs(rows) do
    if buf == vim.t.last_editor then
      api.nvim_buf_set_extmark(pane, ns, i - 1, 0, { end_row = i, hl_group = "CursorLine", hl_eol = true })
      if api.nvim_get_current_win() ~= win then
        api.nvim_win_set_cursor(win, { i, 0 })
      end
    end
    if modified[buf] then
      api.nvim_buf_set_extmark(pane, ns, i - 1, 1, { end_col = 4, hl_group = "DiagnosticWarn" })
    end
  end
  if #rows < api.nvim_win_get_height(win) then
    api.nvim_win_call(win, function()
      fn.winrestview({ topline = 1 })
    end)
  end
  require("edgy.layout").update()
  vim.cmd("redrawstatus!")
end

function M.selected()
  return rows[fn.line(".")]
end

function M.select(remove)
  local buf = M.selected()
  if not buf then
    return
  end
  require("edgy").goto_main()
  if remove then
    close({ buf })
  else
    api.nvim_win_set_buf(0, buf)
  end
end

function M.attach(tree)
  if M.win() ~= -1 then
    return
  end
  local pane = api.nvim_create_buf(false, true)
  vim.t.editors_buf = pane
  vim.bo[pane].filetype = "open-editors"
  vim.bo[pane].bufhidden = "wipe"
  local win = api.nvim_open_win(pane, false, { split = "above", win = tree, height = 5 })
  local wo = vim.wo[win]
  wo.wrap, wo.number, wo.relativenumber, wo.cursorline, wo.list = false, false, false, false, false
  wo.scrolloff, wo.statuscolumn, wo.foldcolumn = 0, "", "0"
  for _, key in ipairs({ "<CR>", "l", "L" }) do
    vim.keymap.set("n", key, function()
      M.select(false)
    end, { buffer = pane, desc = "Open editor" })
  end
  vim.keymap.set("n", "q", function()
    require("sidebar").close()
  end, { buffer = pane, desc = "Close sidebar" })
  vim.keymap.set("n", "x", function()
    M.select(true)
  end, { buffer = pane, desc = "Close editor" })
  vim.keymap.set("n", "za", function()
    require("edgy").get_win():toggle()
  end, { buffer = pane })
  render()
end

local pending = false
api.nvim_create_autocmd({
  "BufEnter",
  "WinEnter",
  "BufAdd",
  "BufDelete",
  "BufFilePost",
  "BufWritePost",
  "WinResized",
  "TextChanged",
  "TextChangedI",
}, {
  callback = function(e)
    local bo = vim.bo[e.buf]
    if
      (e.event == "BufEnter" or e.event == "WinEnter")
      and bo.buftype == ""
      and bo.buflisted
      and api.nvim_win_get_config(0).relative == ""
    then
      vim.t.last_editor = e.buf
    end
    if pending or M.win() == -1 then
      return
    end
    if e.event:match("^TextChanged") and (bo.buftype ~= "" or modified[e.buf] == bo.modified) then
      return
    end
    pending = true
    vim.schedule(function()
      pending = false
      render()
    end)
  end,
})

return M
