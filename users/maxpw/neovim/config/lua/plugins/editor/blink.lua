local spec = {
  "blink.cmp",
  event = "InsertEnter",
  before = function()
    require("config.plugins").packadd("friendly-snippets")
  end,
  opts = {
    -- On top of the "default" preset.
    keymap = {
      -- With preselect off, accept only acts on an item chosen with <C-n>/<C-e>/arrows.
      ["<CR>"] = { "accept", "fallback" },
      -- <C-n>/<C-e> pair down/up; this replaces the preset's <C-e> hide.
      ["<C-e>"] = { "select_prev", "fallback" },
      ["<C-p>"] = { "select_prev", "fallback" },
      ["<C-n>"] = { "select_next", "fallback" },
    },
    completion = {
      -- A second popup beside the menu while typing is noise; <C-space> toggles
      -- it for the selected item (default preset).
      documentation = {
        auto_show = false,
        window = { border = "none" },
      },
      -- Compact menu: no border or icon column, label then kind text.
      menu = {
        border = "none",
        scrollbar = false,
        draw = {
          padding = 1,
          columns = { { "label", "label_description", gap = 1 }, { "kind" } },
          treesitter = { "lsp" },
        },
      },
      list = {
        selection = { preselect = false, auto_insert = false },
      },
    },
    sources = {
      default = function()
        local sources = { "lsp", "path", "snippets", "buffer" }
        -- lz.n loads LazyDev on FileType lua, not automatically on require.
        -- Blink constructs each listed provider even for signature help.
        if vim.bo.filetype == "lua" then
          table.insert(sources, 1, "lazydev")
        end
        return sources
      end,
      providers = {
        lazydev = {
          name = "LazyDev",
          module = "lazydev.integrations.blink",
          score_offset = 100,
        },
      },
    },
    -- Nix builds the Rust matcher; never download a prebuilt binary, and fail
    -- visibly instead of silently falling back to the Lua implementation.
    fuzzy = {
      implementation = "rust",
      prebuilt_binaries = { download = false },
    },
    signature = {
      enabled = true,
      window = { border = "rounded" },
    },
  },
}

spec.after = function()
  require("blink.cmp").setup(spec.opts)
end

return spec
