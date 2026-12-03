return {
  {
    "twoslash-queries.nvim",
    ft = { "typescript", "typescriptreact", "javascript", "javascriptreact" },
    after = function()
      local twoslash = require("twoslash-queries")
      twoslash.setup({
        multi_line = true,
        is_enabled = false,
        highlight = "Comment",
      })
      local function attach(client, bufnr)
        if client and client.name == "tsc" then
          twoslash.attach(client, bufnr)
        end
      end
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("twoslash-attach", { clear = true }),
        callback = function(event)
          attach(vim.lsp.get_client_by_id(event.data.client_id), event.buf)
        end,
      })
      -- The server may have attached before the filetype loaded this plugin.
      for _, client in ipairs(vim.lsp.get_clients({ name = "tsc" })) do
        for bufnr in pairs(client.attached_buffers) do
          attach(client, bufnr)
        end
      end
    end,
    keys = {
      {
        "<leader>tq",
        function()
          if require("twoslash-queries").config.is_enabled then
            vim.cmd("TwoslashQueriesDisable")
            vim.notify("TwoSlash queries disabled", vim.log.levels.INFO)
          else
            vim.cmd("TwoslashQueriesEnable")
            vim.notify("TwoSlash queries enabled", vim.log.levels.INFO)
          end
        end,
        desc = "Toggle TwoSlash Queries",
      },
      {
        "<leader>ti",
        "<cmd>TwoslashQueriesInspect<cr>",
        desc = "Inspect TwoSlash Query",
      },
    },
  },
  {
    "tsc.nvim",
    ft = { "typescript", "typescriptreact" },
    cmd = "TSC",
    after = function()
      require("tsc").setup({
        auto_open_qflist = true,
        pretty_errors = false,
        flags = {
          noEmit = true,
          pretty = "false",
        },
      })
    end,
    keys = {
      {
        "<leader>tc",
        "<cmd>TSC<cr>",
        desc = "Run TypeScript Compiler",
      },
    },
  },
}
