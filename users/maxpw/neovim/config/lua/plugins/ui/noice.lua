return {
  "noice.nvim",
  event = "DeferredUIEnter",
  opts = {
    lsp = {
      override = {
        ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
        ["vim.lsp.util.stylize_markdown"] = true,
      },
    },
    routes = {
      {
        filter = {
          event = "msg_show",
          any = {
            { find = "%d+L, %d+B" },
            { find = "; after #%d+" },
            { find = "; before #%d+" },
          },
        },
        view = "mini",
      },
    },
    -- Noice hard-codes rounded borders instead of reading 'winborder'.
    views = {
      cmdline_popup = { border = { style = "solid" } },
      cmdline_input = { border = { style = "solid" } },
      confirm = { border = { style = "solid" } },
      popup = { border = { style = "solid" } },
    },
    presets = {
      bottom_search = true,
      command_palette = true,
      long_message_to_split = true,
    },
  },
  after = function(plugin)
    require("noice").setup(plugin.opts)
  end,
}
