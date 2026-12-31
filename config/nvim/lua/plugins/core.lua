-- Catppuccin Mocha (dark only) — the user never uses macOS light appearance.
-- Use the plugin's flavour name to avoid Neovim's bundled catppuccin.vim.
local colorscheme = vim.env.NVIM_COLORSCHEME or "catppuccin-mocha"

local function search(source, scope)
  return function()
    return require("workspace").pick(source, scope)
  end
end

return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      -- Inherit the terminal background and Ghostty transparency.
      transparent_background = true,
      -- Floating windows (including Snacks pickers) opt in separately.
      float = { transparent = true },
      -- Apply Mocha colors to Neovim's embedded terminal.
      term_colors = true,
      -- LazyVim leaves auto_integrations on, which walks the whole lazy.nvim
      -- plugin list on every startup (~15ms of a ~100ms boot) to guess this
      -- same table. The plugin set here is declared, not discovered, so the
      -- guessing buys nothing. Add an entry when adding a themed plugin.
      auto_integrations = false,
      integrations = {
        blink_cmp = { style = "bordered" },
        bufferline = true,
        dashboard = true,
        diffview = true,
        flash = true,
        gitsigns = true,
        grug_far = true,
        lsp_trouble = true,
        markdown = true,
        mason = true,
        mini = { enabled = true, indentscope_color = "overlay2" },
        native_lsp = { enabled = true },
        neo_tree = true,
        noice = true,
        notifier = true,
        render_markdown = true,
        semantic_tokens = true,
        snacks = true,
        treesitter = true,
        treesitter_context = true,
        which_key = true,
      },
    },
  },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = colorscheme,
    },
  },

  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      -- Regex is already ensured by LazyVim core. Keep only gitignore,
      -- which no enabled language extra currently guarantees.
      ensure_installed = {
        "gitignore",
      },
    },
  },

  {
    "folke/snacks.nvim",
    keys = {
      { "<leader><space>", search("files"), desc = "Find workspace files" },
      { "<leader>/", search("grep"), desc = "Grep workspace" },
      { "<leader>ff", search("files", "Repository"), desc = "Find repository files" },
      { "<leader>sg", search("grep", "Repository"), desc = "Grep repository" },
    },
    opts = {
      -- Inline image/mermaid/math rendering in markdown and image buffers.
      -- Opt-in module (off by default): without this the imagemagick,
      -- ghostscript, and mermaid-cli Homebrew deps
      -- would go unused. Ghostty supplies the Kitty graphics protocol.
      image = { enabled = true },
      notifier = {
        -- Keep notifications visible longer (default 3000ms is easy to miss).
        timeout = 5000,
      },
      picker = {
        -- Include dotfiles across sibling repos. Alt-i bypasses ignore files,
        -- but these explicit exclusions still apply to fd and ripgrep.
        -- Source defaults override global picker options (notably files.hidden).
        sources = {
          files = { hidden = true, ignored = false },
          grep = { hidden = true, ignored = false },
        },
        exclude = {
          "**/.git",
          "**/.pytest_cache",
          "**/.terraform",
          "**/.venv",
          "**/__pycache__",
          "**/venv",
          "**/node_modules",
        },
      },
    },
  },
}
