return {
  { "folke/persistence.nvim", enabled = false },
  {
    "rmagatti/auto-session",
    lazy = false,
    config = function()
      require("workspace_sessions").setup()
    end,
  },
}
