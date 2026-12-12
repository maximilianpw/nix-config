-- Outside tmux the plugin only runs wincmd, so in a Rex or Herdr pane each key
-- moves to the next multiplexer pane once no Neovim window lies that way.
-- Rex's own ctrl+hjkl bindings (files/managed/.config/rex/init.lua) pass the
-- keys through to Neovim; in Herdr the vim-herdr-navigation plugin does.
-- Without that plugin, Herdr moves focus on ctrl+alt+hjkl.
local function outer_focus(direction)
  if vim.env.REX_SESSION and vim.fn.executable("rex") == 1 then
    return { "rex", "focus", direction }
  end
  if vim.env.HERDR_ENV == "1" and vim.fn.executable("herdr") == 1 then
    return { "herdr", "pane", "focus", "--direction", direction, "--current" }
  end
end

local function navigate(wincmd, command, direction)
  return function()
    local focus = not vim.env.TMUX and outer_focus(direction)
    if not focus then
      vim.cmd(command)
      return
    end
    local window = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(wincmd)
    if vim.api.nvim_get_current_win() == window then
      vim.system(focus)
    end
  end
end

return {
  "vim-tmux-navigator",
  event = "DeferredUIEnter",
  before = function()
    vim.g.tmux_navigator_no_mappings = 1
  end,
  keys = {
    { "<C-h>", navigate("h", "TmuxNavigateLeft", "left"), desc = "Navigate left (tmux/Rex/Herdr/nvim)" },
    { "<C-j>", navigate("j", "TmuxNavigateDown", "down"), desc = "Navigate down (tmux/Rex/Herdr/nvim)" },
    { "<C-k>", navigate("k", "TmuxNavigateUp", "up"), desc = "Navigate up (tmux/Rex/Herdr/nvim)" },
    { "<C-l>", navigate("l", "TmuxNavigateRight", "right"), desc = "Navigate right (tmux/Rex/Herdr/nvim)" },
  },
}
