-- codediff.nvim: repository review and side-by-side diffs. Its native diff
-- library is built by nixpkgs (users/maxpw/neovim/plugins.nix), never downloaded.
return {
  "codediff.nvim",
  cmd = "CodeDiff",
  keys = {
    { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "Diff Repository (CodeDiff)" },
    { "<leader>gD", "<cmd>CodeDiff history<cr>", desc = "Git History (CodeDiff)" },
  },
  after = function()
    -- nixpkgs links a built file watcher into the plugin. If that link ever
    -- disappears, poll instead of downloading into the read-only store.
    vim.env.CODEDIFF_WATCHER_NO_AUTO_INSTALL = "1"
    require("codediff").setup({})
  end,
}
