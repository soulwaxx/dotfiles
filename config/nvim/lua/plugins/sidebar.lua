-- Only manage the left sidebar, not terminals, Trouble or other splits.
return {
  {
    "folke/edgy.nvim",
    lazy = false,
    config = function()
      local sidebar = require("sidebar")
      require("edgy").setup(sidebar.layout())
      sidebar.setup()
    end,
  },
  {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    -- Replace LazyVim's directory loader: only start Neo-tree's asynchronous
    -- scan if session restoration won't be rebuilding the sidebar itself.
    init = function()
      vim.api.nvim_create_autocmd("BufEnter", {
        once = true,
        callback = function()
          local arg = vim.fn.argv(0)
          if
            type(arg) == "string"
            and vim.fn.isdirectory(arg) == 1
            and not require("workspace_sessions").launch(arg)
          then
            require("neo-tree")
          end
        end,
      })
    end,
    keys = {
      { "<leader>e", "<leader>fe", desc = "Toggle sidebar", remap = true },
      { "<leader>E", "<leader>fE", desc = "Show sidebar at workspace root", remap = true },
      { "<leader>be", false },
      { "<leader>ge", false },
      {
        "<leader>fe",
        function()
          require("sidebar").toggle()
        end,
        desc = "Toggle sidebar",
      },
      {
        "<leader>fE",
        function()
          require("sidebar").show(require("workspace").root())
        end,
        desc = "Show sidebar at workspace root",
      },
    },
    opts = function(_, opts)
      local editors = require("sidebar.editors")
      opts.sources = { "filesystem" }
      opts.source_selector = { winbar = false }
      opts.window.width = 36
      vim.list_extend(opts.open_files_do_not_replace_types, { "open-editors", "neo-tree" })
      opts.filesystem.window = { mappings = require("sidebar.explorer").mappings() }
      opts.filesystem.filtered_items = {
        hide_dotfiles = false,
        hide_gitignored = false,
        hide_by_name = { "node_modules", ".terraform", ".venv", "venv", ".pytest_cache", "__pycache__" },
        never_show = { ".git" },
      }
      opts.event_handlers = {
        {
          event = "neo_tree_window_after_open",
          handler = function(e)
            if e.position ~= "left" then
              return
            end
            vim.schedule(function()
              if not vim.api.nvim_win_is_valid(e.winid) or e.tabid ~= vim.api.nvim_get_current_tabpage() then
                return
              end
              if vim.t.sidebar_starting then
                vim.t.sidebar_starting = nil
                if vim.api.nvim_get_current_win() == e.winid then
                  vim.cmd.wincmd("l")
                end
              end
              editors.attach(e.winid)
              local pane = editors.win()
              vim.api.nvim_create_autocmd("WinClosed", {
                pattern = tostring(e.winid),
                once = true,
                callback = vim.schedule_wrap(function()
                  if vim.api.nvim_win_is_valid(pane) then
                    vim.api.nvim_win_close(pane, false)
                  end
                end),
              })
            end)
          end,
        },
      }
    end,
  },
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      table.insert(opts.options.offsets, { filetype = "open-editors", text = "Workspace", highlight = "Directory" })
    end,
  },
}
