return {

  { -- Linting
    "nvim-lint",
    event = { "BufReadPre", "BufNewFile" },
    after = function()
      local lint = require("lint")
      local fs = require("util.fs")
      local tooling = require("util.tooling")

      -- Resolve oxlint from the buffer, not Neovim's cwd: the nearest config
      -- (unbounded, so ~/.oxlintrc.json applies to the zero-config fallback),
      -- run from its directory so relative plugins and ignores resolve, by the
      -- project's pinned binary when it has one. nvim-lint's `args` must be a
      -- list, so a whole-list choice needs the linter itself to be a function.
      local oxlint = lint.linters.oxlint
      lint.linters.oxlint = function()
        local dir = vim.fn.expand("%:p:h")
        local cfg = vim.fs.find(tooling.oxlint, { upward = true, path = dir })[1]
        return vim.tbl_extend("force", oxlint, {
          cmd = fs.find_upward_until({ "node_modules/.bin/oxlint" }, dir) or "oxlint",
          cwd = cfg and vim.fs.dirname(cfg) or dir,
          args = cfg and { "--format", "github", "-c", cfg } or oxlint.args,
        })
      end

      -- JS/TS lint ownership: ESLint and Biome diagnostics come from their LSPs;
      -- nvim-lint adds oxlint where tooling.runs_oxlint says so.
      local js_ts_fts = { "javascript", "javascriptreact", "typescript", "typescriptreact" }

      lint.linters_by_ft = {
        dockerfile = { "hadolint" },
        terraform = { "tflint" },
        text = { "vale" },
        nix = { "nix" },
        blood = { "blood" },
      }

      --- Get the effective linter list for a buffer, including dynamic JS/TS linters
      local function get_linters(bufnr)
        local ft = vim.bo[bufnr].filetype
        -- blood lint reads the package from disk, so unsaved edits would shift its spans.
        if ft == "blood" and vim.bo[bufnr].modified then
          return {}
        end
        local configured = lint.linters_by_ft[ft]
        local linters = configured and vim.list_slice(configured) or {}
        if vim.tbl_contains(js_ts_fts, ft) and tooling.runs_oxlint(bufnr) then
          table.insert(linters, "oxlint")
        end
        return linters
      end

      local function run_linters(bufnr)
        bufnr = bufnr or vim.api.nvim_get_current_buf()
        if not vim.bo[bufnr].modifiable then
          return
        end
        local linters = get_linters(bufnr)
        if #linters > 0 then
          lint.try_lint(linters)
        end
      end

      local lint_augroup = vim.api.nvim_create_augroup("lint", { clear = true })

      -- FileType rather than BufEnter: the filetype is set, and switching
      -- windows does not re-lint.
      vim.api.nvim_create_autocmd({ "FileType", "InsertLeave", "BufWritePost" }, {
        group = lint_augroup,
        callback = function(ev)
          run_linters(ev.buf)
        end,
      })

      -- Manual command to run everything immediately
      vim.api.nvim_create_user_command("LintNow", function(opts)
        local all = opts.args == "all"
        if all then
          lint.try_lint()
        else
          run_linters()
        end
      end, { desc = "Run linters (add :LintNow all for raw try_lint)", nargs = "?" })
    end,
  },
}
