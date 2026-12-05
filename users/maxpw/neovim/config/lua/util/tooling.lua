-- Canonical config-file name lists for JS/TS tooling.
-- Shared by conform (formatting) and nvim-lint (linting) so the "what files mark
-- a prettier/biome/oxfmt/oxlint/eslint project" answer lives in one place.

local M = {}

-- https://prettier.io/docs/configuration
M.prettier = {
  ".prettierrc",
  ".prettierrc.json",
  ".prettierrc.yml",
  ".prettierrc.yaml",
  ".prettierrc.json5",
  ".prettierrc.js",
  ".prettierrc.cjs",
  ".prettierrc.mjs",
  ".prettierrc.ts",
  ".prettierrc.cts",
  ".prettierrc.mts",
  ".prettierrc.toml",
  "prettier.config.js",
  "prettier.config.cjs",
  "prettier.config.mjs",
  "prettier.config.ts",
  "prettier.config.cts",
  "prettier.config.mts",
}

M.biome = {
  "biome.json",
  "biome.jsonc",
  ".biome.json",
  ".biome.jsonc",
}

-- The files nvim-lspconfig's eslint server requires before it attaches.
M.eslint = {
  ".eslintrc",
  ".eslintrc.js",
  ".eslintrc.cjs",
  ".eslintrc.yaml",
  ".eslintrc.yml",
  ".eslintrc.json",
  "eslint.config.js",
  "eslint.config.mjs",
  "eslint.config.cjs",
  "eslint.config.ts",
  "eslint.config.mts",
  "eslint.config.cts",
}

-- Mirrors conform's oxfmt root markers, minus Vite configs, which mark a Vite
-- project rather than an oxfmt one.
M.oxfmt = {
  ".oxfmtrc.json",
  ".oxfmtrc.jsonc",
  "oxfmt.config.ts",
  "oxfmt.config.mts",
}

M.oxlint = {
  "oxlintrc.json",
  ".oxlintrc.json",
  "oxlint.config.ts",
}

local function read_package(path)
  local ok_read, lines = pcall(vim.fn.readfile, path)
  if not ok_read then
    return nil
  end
  local ok_decode, package = pcall(vim.json.decode, table.concat(lines, "\n"))
  if not ok_decode or type(package) ~= "table" then
    return nil
  end
  return package
end

local function package_has_prettier(path)
  local package = read_package(path)
  if not package then
    return false
  end

  local prettier = package.prettier
  if type(prettier) == "string" then
    return prettier ~= ""
  end
  return type(prettier) == "table" and not vim.islist(prettier)
end

function M.has_prettier_config(bufnr)
  local fs = require("util.fs")
  return fs.has_config(bufnr, M.prettier) or fs.has_config(bufnr, { "package.json" }, package_has_prettier)
end

-- Mirrors the package.json keys the eslint and biome language servers accept.
local function package_configures_linter(path)
  local package = read_package(path)
  return package ~= nil and (package.eslintConfig ~= nil or package.biomejs ~= nil)
end

--- oxlint lints a JS/TS buffer when the project configures oxlint, and as the
--- zero-config fallback when the project configures no linter at all; a
--- project's own ESLint or Biome setup is otherwise left to run alone.
--- @param bufnr integer
--- @return boolean
function M.runs_oxlint(bufnr)
  local fs = require("util.fs")
  if fs.has_config(bufnr, M.oxlint) then
    return true
  end
  return not (
    fs.has_config(bufnr, M.eslint)
    or fs.has_config(bufnr, M.biome)
    or fs.has_config(bufnr, { "package.json" }, package_configures_linter)
  )
end

return M
