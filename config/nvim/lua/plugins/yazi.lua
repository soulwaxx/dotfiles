return {
  "mikavilpas/yazi.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  opts = { open_for_directories = false },
  keys = {
    {
      "<leader>fy",
      function()
        local file = vim.api.nvim_buf_get_name(0)
        local path = vim.bo.buftype == "" and file ~= "" and file or vim.fn.getcwd()
        -- In quickfix buffers yazi.nvim ignores the path and opens the list instead.
        if vim.bo.buftype == "quickfix" then
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.fn.win_gettype(win) == "" then
              vim.api.nvim_set_current_win(win)
              break
            end
          end
          if vim.bo.buftype == "quickfix" then
            vim.cmd("new")
          end
        end
        require("yazi").yazi(nil, path)
      end,
      desc = "Open Yazi at current file",
      mode = "n",
    },
  },
}
