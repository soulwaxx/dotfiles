-- Custom snacks dashboard: compact header, curated action keys.
-- Overrides LazyVim's default dashboard preset while keeping the snacks engine.
return {
  {
    "folke/snacks.nvim",
    opts = {
      dashboard = {
        preset = {
					-- stylua: ignore
          header = [[]],
					-- stylua: ignore
					---@type snacks.dashboard.Item[]
					keys = {
						{ icon = " ", key = "f", desc = "Find File", action = ":lua require('workspace').pick('files')" },
						{ icon = " ", key = "g", desc = "Find Text", action = ":lua require('workspace').pick('grep')" },
						{ icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
						{ icon = " ", key = "w", desc = "Git Workspace", action = ":lua require('workspace_git').pick()" },
						{ icon = " ", key = "c", desc = "Config", action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})" },
						{ icon = " ", key = "p", desc = "Recent Workspaces", action = ":lua require('workspace_sessions').recent()" },
						{ icon = " ", key = "s", desc = "Restore Workspace", action = ":lua require('workspace_sessions').restore()" },
						{ icon = " ", key = "n", desc = "Start Fresh", action = ":lua vim.cmd.enew(); require('sidebar').show()" },
						{ icon = " ", key = "q", desc = "Quit", action = ":qa" },
					},
        },
      },
    },
  },
}
