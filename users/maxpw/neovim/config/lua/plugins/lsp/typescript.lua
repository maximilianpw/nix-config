-- The TypeScript language server is TypeScript 7's native `tsc --lsp`, enabled
-- with the other servers in plugins/lsp/init.lua.
return {
  {
    "package-info.nvim",
    -- Only relevant for package.json, not every JSON file
    event = "BufRead package.json",
    after = function(plugin)
      require("package-info").setup(plugin.opts)
    end,
    opts = {
      highlights = {
        up_to_date = {
          fg = "#3C4048",
        },
        outdated = {
          fg = "#fc514e",
        },
      },
    },
  },
}
