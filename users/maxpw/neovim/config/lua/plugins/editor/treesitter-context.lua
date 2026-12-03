-- Keeps the enclosing function/class header visible while scrolling.
local opts = {
  max_lines = 3,
  multiline_threshold = 3,
}

return {
  "nvim-treesitter-context",
  event = { "BufReadPost", "BufNewFile" },
  keys = {
    { "<leader>uc", "<cmd>TSContext toggle<cr>", desc = "Toggle Treesitter Context" },
  },
  after = function()
    require("treesitter-context").setup(opts)
  end,
}
