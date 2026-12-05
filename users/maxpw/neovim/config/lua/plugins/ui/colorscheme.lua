-- Colorscheme. Loaded eagerly with high priority so it applies before other UI plugins.
return {
  "catppuccin",
  lazy = false,
  priority = 1000,
  after = function()
    require("catppuccin").setup({
      flavour = "mocha",
      -- Border cells take the float's background, so the 'winborder' space
      -- frame reads as padding and titles render as labels.
      float = { solid = true },
      -- Noice paints its cmdline and confirm popups with Normal and accent
      -- borders; give them the float surface like every other popup.
      custom_highlights = function()
        local float, border = { link = "NormalFloat" }, { link = "FloatBorder" }
        return {
          NoiceCmdlinePopup = float,
          NoiceConfirm = float,
          NoiceCmdlinePopupBorder = border,
          NoiceCmdlinePopupBorderSearch = border,
          NoiceConfirmBorder = border,
        }
      end,
    })
    vim.cmd.colorscheme("catppuccin")
  end,
}
