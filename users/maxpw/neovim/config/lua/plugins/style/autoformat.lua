local prettier_ft = {
  "javascript",
  "javascriptreact",
  "typescript",
  "typescriptreact",
  "css",
  "scss",
  "less",
  "html",
  "json",
  "jsonc",
  "yaml",
  "markdown",
  "graphql",
}

local prettier_ft_set = {}
for _, ft in ipairs(prettier_ft) do
  prettier_ft_set[ft] = true
end

-- Biome's formatter does not support every filetype handled by Prettier.
local biome_ft = {
  javascript = true,
  javascriptreact = true,
  typescript = true,
  typescriptreact = true,
  css = true,
  json = true,
  jsonc = true,
  graphql = true,
}

-- Like oxlint, oxfmt is the zero-config fallback: it formats only when the
-- project configures no formatter at all. A Biome project's unsupported
-- filetypes stay unformatted rather than gaining a second style.
local oxfmt_fallback_config = vim.fs.joinpath(vim.env.HOME or "~", ".oxfmtrc.json")

local function web_formatters(bufnr, ft)
  local fs = require("util.fs")
  local tooling = require("util.tooling")

  local has_biome = fs.has_config(bufnr, tooling.biome)
  if biome_ft[ft] and has_biome then
    return { "biome", stop_after_first = true }
  end
  if fs.has_config(bufnr, tooling.oxfmt) then
    return { "oxfmt" }
  end
  if tooling.has_prettier_config(bufnr) then
    return { "prettierd", "prettier", stop_after_first = true }
  end
  if has_biome then
    return {}
  end
  return { "oxfmt_fallback" }
end

local function format_options(bufnr)
  local ft = vim.bo[bufnr].filetype
  if prettier_ft_set[ft] then
    -- These filetypes are project-tool owned. In particular, an ESLint root is
    -- not a formatter: the ESLint LSP has formatting disabled.
    return { timeout_ms = 2000, lsp_format = "never" }
  end

  return {
    timeout_ms = 2000,
    lsp_format = (ft == "c" or ft == "cpp") and "never" or "fallback",
  }
end

local function format_buffer()
  local options = format_options(0)
  options.async = true
  require("conform").format(options)
end

local function format_on_save(bufnr)
  if vim.b[bufnr].format_on_save == false then
    return nil
  end
  return format_options(bufnr)
end

local function toggle_format_on_save()
  local enabled = vim.b.format_on_save == false
  vim.b.format_on_save = enabled
  vim.notify("Format on save " .. (enabled and "on" or "off") .. " for this buffer", vim.log.levels.INFO)
end

local spec = {
  "conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    { "<leader>cf", format_buffer, mode = { "n", "v" }, desc = "Format buffer (Conform)" },
    { "<leader>uf", toggle_format_on_save, desc = "Toggle Format on Save (buffer)" },
  },
  opts = function()
    local formatters_by_ft = {
      lua = { "stylua" },
      nix = { "alejandra" },
      c = { "clang_format" },
      cpp = { "clang_format" },
      rust = { "rustfmt" },
      terraform = { "terraform_fmt" },
      python = { "ruff_format" },
      sh = { "shfmt" },
      bash = { "shfmt" },
      zsh = { "shfmt" },
      toml = { "taplo" },
    }

    for _, ft in ipairs(prettier_ft) do
      formatters_by_ft[ft] = function(bufnr)
        return web_formatters(bufnr, ft)
      end
    end

    return {
      notify_on_error = true,

      format_on_save = format_on_save,

      formatters_by_ft = formatters_by_ft,

      formatters = {
        -- Explicit -c so the result does not depend on Neovim's cwd.
        oxfmt_fallback = {
          inherit = "oxfmt",
          prepend_args = { "--config", oxfmt_fallback_config },
          condition = function()
            return vim.uv.fs_stat(oxfmt_fallback_config) ~= nil
          end,
        },
      },
    }
  end,
}

spec.after = function()
  require("conform").setup(spec.opts())
end

return spec
