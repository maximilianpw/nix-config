-- JS/TS lint ownership: when oxlint runs alongside a project's own linters.
local root = assert(vim.env.NVIM_CONFIG_TEST_ROOT, "NVIM_CONFIG_TEST_ROOT is required")
vim.opt.runtimepath:prepend(root)
local tooling = require("util.tooling")

local temp = vim.fn.tempname()
local failures = {}

local function buffer_in(name, configs)
  local repo = vim.fs.joinpath(temp, name)
  vim.fn.mkdir(vim.fs.joinpath(repo, ".git"), "p")
  vim.fn.mkdir(vim.fs.joinpath(repo, "src"), "p")
  for config, contents in pairs(configs) do
    vim.fn.writefile({ contents }, vim.fs.joinpath(repo, config), "b")
  end
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(repo, "src", "main.ts"))
  return bufnr
end

for _, case in ipairs({
  { name = "no-config", configs = {}, want = true },
  { name = "oxlint", configs = { [".oxlintrc.json"] = "{}" }, want = true },
  { name = "oxlint-ts-with-eslint", configs = { ["oxlint.config.ts"] = "", ["eslint.config.js"] = "" }, want = true },
  { name = "oxlint-with-eslint", configs = { [".oxlintrc.json"] = "{}", ["eslint.config.js"] = "" }, want = true },
  { name = "eslint", configs = { ["eslint.config.mjs"] = "" }, want = false },
  { name = "eslint-legacy", configs = { [".eslintrc.json"] = "{}" }, want = false },
  { name = "biome", configs = { ["biome.json"] = "{}" }, want = false },
  { name = "biome-hidden", configs = { [".biome.jsonc"] = "{}" }, want = false },
  { name = "package-eslint", configs = { ["package.json"] = '{"eslintConfig":{}}' }, want = false },
  { name = "package-plain", configs = { ["package.json"] = '{"name":"x"}' }, want = true },
}) do
  if tooling.runs_oxlint(buffer_in(case.name, case.configs)) ~= case.want then
    failures[#failures + 1] = case.name .. ": oxlint should " .. (case.want and "" or "not ") .. "run"
  end
end

-- A file outside any repository still gets the fallback.
local loose = vim.api.nvim_create_buf(false, true)
vim.api.nvim_buf_set_name(loose, vim.fs.joinpath(temp, "loose", "scratch.ts"))
if not tooling.runs_oxlint(loose) then
  failures[#failures + 1] = "file outside a repository got no fallback linter"
end

vim.fn.delete(temp, "rf")
assert(#failures == 0, table.concat(failures, "\n"))
print("linting checks passed")
