-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Quick escape from insert mode
vim.keymap.set("i", "jk", "<Esc>", { desc = "Escape insert mode" })

-- Ghostty forwards cmd+w as CSI-u (modules/ghostty.nix) so it reaches Neovim.
vim.keymap.set("n", "<D-w>", function()
  Snacks.bufdelete()
end, { desc = "Close buffer" })

-- Builtin undo tree (packadd'ed in config/options.lua). Branches of the undo
-- history are unreachable with plain u/<C-r>, which only walk one line of it.
vim.keymap.set("n", "<leader>uu", "<cmd>Undotree<cr>", { desc = "Undo tree" })

local sidebar = require("sidebar")
local editors = require("sidebar.editors")
vim.keymap.set("n", "<leader>bs", editors.save_all, { desc = "Save all editors" })
vim.keymap.set("n", "<leader>ba", editors.close_all, { desc = "Close all editors" })
vim.keymap.set("n", "<leader>bo", editors.close_others, { desc = "Close other editors" })
vim.keymap.set("n", "<leader>bc", editors.close_saved, { desc = "Close saved editors" })
vim.keymap.set("n", "<C-h>", function()
  local left = vim.fn.win_getid(vim.fn.winnr("h"))
  if left == vim.api.nvim_get_current_win() or require("edgy").get_win(left) then
    sidebar.focus()
  else
    vim.cmd.wincmd("h")
  end
end, { desc = "Go left or focus Explorer" })
vim.keymap.set("n", "<C-l>", function()
  if require("edgy").get_win() then
    require("edgy").goto_main()
  else
    vim.cmd.wincmd("l")
  end
end, { desc = "Return to editor or go right" })

-- Re-root the Files panel at the current file's git repo, useful in a
-- workspace holding many sibling repositories.
vim.keymap.set("n", "<leader>er", function()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    return
  end
  local root = Snacks.git.get_root(file)
  if not root then
    vim.notify("No git repo for " .. file, vim.log.levels.WARN)
    return
  end
  sidebar.show(root)
end, { desc = "Explorer: re-root at file's git repo" })

-- Workspace git overview: pick a sibling repo with uncommitted/unpushed work
-- and re-root the explorer there. Complements <leader>er (which re-roots at the
-- current file's repo) for when no relevant file is open yet.
vim.keymap.set("n", "<leader>gw", function()
  require("workspace_git").pick()
end, { desc = "Git: workspace repos with changes" })
