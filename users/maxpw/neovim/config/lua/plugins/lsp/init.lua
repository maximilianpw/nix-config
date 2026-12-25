return {
  -- Lua dev ergonomics (luv/vim types for better completion)
  {
    "lazydev.nvim",
    ft = "lua",
    after = function(plugin)
      require("lazydev").setup(plugin.opts)
    end,
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },

  -- Native LSP configuration
  {
    "nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    after = function()
      -- Diagnostics UI
      vim.diagnostic.config({
        virtual_text = {
          spacing = 4,
          source = "if_many",
          prefix = "●",
          severity = { min = vim.diagnostic.severity.WARN }, -- Only show warnings+
        },
        float = {
          source = true,
          header = "",
          prefix = "",
          focusable = true, -- Allow interacting with diagnostic floats
          max_width = 80,
        },
        signs = {
          severity = { min = vim.diagnostic.severity.HINT },
          priority = 20, -- Show diagnostics above other signs
          text = {
            [vim.diagnostic.severity.ERROR] = " ",
            [vim.diagnostic.severity.WARN] = " ",
            [vim.diagnostic.severity.HINT] = " ",
            [vim.diagnostic.severity.INFO] = " ",
          },
        },
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        jump = {
          on_jump = function(diagnostic, bufnr)
            if diagnostic then
              vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
            end
          end,
        },
      })

      -- Inject schemastore schemas into jsonls/yamlls. schemastore.nvim is a
      -- Nix start plugin, so it is always on the runtimepath.
      local schemastore = require("schemastore")
      vim.lsp.config("jsonls", {
        settings = {
          json = {
            schemas = schemastore.json.schemas(),
          },
        },
      })
      vim.lsp.config("yamlls", {
        settings = {
          yaml = {
            schemas = schemastore.yaml.schemas(),
          },
        },
      })

      -- Base configs come from nvim-lspconfig; after/lsp/<name>.lua overrides them.
      -- rust-analyzer is managed by rustaceanvim.
      local servers = {
        "astro",
        "bashls",
        "biome",
        "blood",
        "cssls",
        "dockerls",
        "eslint",
        "html",
        "jsonls",
        "lua_ls",
        "nil_ls",
        "nushell",
        "ruff",
        "tailwindcss",
        "taplo",
        -- TypeScript 7's native server; prefers a project's node_modules/.bin/tsc
        -- when it is 7.0+, else tooling.nix's typescript.
        "tsc",
        "yamlls",
      }
      vim.lsp.enable(servers)

      -- LspAttach autocmd for keybindings
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("native-lsp-attach", { clear = true }),
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if not client then
            return
          end

          local bufnr = event.buf

          -- Keymaps
          local map = function(keys, func, desc, mode)
            mode = mode or "n"
            vim.keymap.set(mode, keys, func, { buffer = bufnr, desc = "LSP: " .. desc })
          end

          local picker = require("snacks").picker
          map("gd", picker.lsp_definitions, "Goto Definition")
          map("gr", picker.lsp_references, "Goto References")
          map("gI", picker.lsp_implementations, "Goto Implementation")
          map("gt", picker.lsp_type_definitions, "Goto Type Definition")
          map("<leader>cr", vim.lsp.buf.rename, "Rename")
          map("<leader>ca", vim.lsp.buf.code_action, "Code Action", { "n", "x" })
          map("gD", vim.lsp.buf.declaration, "Goto Declaration")
          map("K", vim.lsp.buf.hover, "Hover Documentation")
          map("<leader>Q", vim.diagnostic.open_float, "Show line diagnostics")
          -- Formatting keys and policy are owned by plugins/style/autoformat.lua.

          -- TypeScript 7's own request: the implementation behind a .d.ts,
          -- or the ordinary definition when there is none.
          local experimental = client.server_capabilities.experimental
          if type(experimental) == "table" and experimental.customSourceDefinitionProvider then
            map("<leader>cs", function()
              require("util.lsp").goto_source_definition(client, bufnr)
            end, "Goto Source Definition")
          end

          local function source_action(kind)
            return function()
              vim.lsp.buf.code_action({ context = { only = { kind }, diagnostics = {} }, apply = true })
            end
          end
          map("<leader>co", source_action("source.organizeImports"), "Organize Imports")
          map("<leader>cu", source_action("source.removeUnusedImports"), "Remove Unused Imports")
          map("<leader>cF", source_action("source.fixAll"), "Fix All")

          map("<leader>ci", function()
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
          end, "Toggle Inlay Hints")

          -- Document highlighting of the symbol under the cursor is handled by
          -- snacks.nvim's `words` module (see plugins/ui/snacks.lua).
        end,
      })
    end,
  },
}
