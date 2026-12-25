local root = assert(vim.env.NVIM_CONFIG_TEST_ROOT, "NVIM_CONFIG_TEST_ROOT is required")
vim.opt.runtimepath:prepend(root)

local temp = vim.fn.tempname()
vim.fn.mkdir(temp, "p")

local function cleanup()
  vim.fn.delete(temp, "rf")
end

local function expect(condition, message)
  if not condition then
    cleanup()
    error(message)
  end
end

local function write(path, contents)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile({ contents or "{}" }, path, "b")
end

local function fixture(name, configs, relative, ft)
  local repo = vim.fs.joinpath(temp, name)
  vim.fn.mkdir(vim.fs.joinpath(repo, ".git"), "p")
  for config, contents in pairs(configs) do
    write(vim.fs.joinpath(repo, config), contents)
  end
  local path = vim.fs.joinpath(repo, relative)
  write(path, "fixture")
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(bufnr, path)
  vim.bo[bufnr].filetype = ft
  return bufnr
end

local spec = dofile(vim.fs.joinpath(root, "lua", "plugins", "style", "autoformat.lua"))
local opts = spec.opts()
local function names(bufnr, ft)
  return table.concat(opts.formatters_by_ft[ft](bufnr), ",")
end

for _, case in ipairs({
  { "ts", "typescript" },
  { "md", "markdown" },
  { "yaml", "yaml" },
  { "html", "html" },
}) do
  local bufnr = fixture("prettier-" .. case[1], { [".prettierrc"] = "{}" }, "src/file." .. case[1], case[2])
  expect(names(bufnr, case[2]) == "prettierd,prettier", case[2] .. " did not select Prettier")
end

local biome = fixture("biome-only", { ["biome.json"] = "{}" }, "src/file.ts", "typescript")
expect(names(biome, "typescript") == "biome", "Biome-only TypeScript selection")
local unsupported = fixture("biome-markdown", { ["biome.json"] = "{}" }, "README.md", "markdown")
expect(names(unsupported, "markdown") == "", "unsupported Biome filetype was selected")
expect(
  table.concat(opts.formatters_by_ft.markdown(unsupported), ",") == "",
  "formatters_by_ft disagreed with ownership"
)

local mixed = fixture("mixed", { ["biome.json"] = "{}", [".prettierrc"] = "{}" }, "src/file.ts", "typescript")
expect(names(mixed, "typescript") == "biome", "Biome did not own a mixed supported project")
local mixed_md = fixture("mixed-md", { ["biome.json"] = "{}", [".prettierrc"] = "{}" }, "README.md", "markdown")
expect(names(mixed_md, "markdown") == "prettierd,prettier", "Prettier did not own mixed Markdown")

for _, case in ipairs({
  { name = "oxfmt-ts", configs = { [".oxfmtrc.json"] = "{}" }, file = "src/file.ts", ft = "typescript", want = "oxfmt" },
  { name = "oxfmt-ts-config", configs = { ["oxfmt.config.ts"] = "" }, file = "src/file.ts", ft = "typescript", want = "oxfmt" },
  {
    name = "oxfmt-over-prettier",
    configs = { [".oxfmtrc.jsonc"] = "{}", [".prettierrc"] = "{}" },
    file = "src/file.ts",
    ft = "typescript",
    want = "oxfmt",
  },
  {
    name = "biome-over-oxfmt",
    configs = { ["biome.json"] = "{}", [".oxfmtrc.json"] = "{}" },
    file = "src/file.ts",
    ft = "typescript",
    want = "biome",
  },
  {
    name = "oxfmt-biome-markdown",
    configs = { ["biome.json"] = "{}", [".oxfmtrc.json"] = "{}" },
    file = "README.md",
    ft = "markdown",
    want = "oxfmt",
  },
  { name = "vite-is-not-oxfmt", configs = { ["vite.config.ts"] = "", [".prettierrc"] = "{}" }, file = "src/file.ts", ft = "typescript", want = "prettierd,prettier" },
}) do
  local bufnr = fixture(case.name, case.configs, case.file, case.ft)
  expect(names(bufnr, case.ft) == case.want, case.name .. " selected " .. names(bufnr, case.ft))
end

-- oxfmt is the zero-config fallback wherever no formatter is configured; ESLint
-- is a linter, not a formatter.
for _, case in ipairs({
  { name = "eslint-only", configs = { ["eslint.config.js"] = "export default []" } },
  { name = "no-config", configs = {} },
}) do
  local bufnr = fixture(case.name, case.configs, "src/file.ts", "typescript")
  expect(names(bufnr, "typescript") == "oxfmt_fallback", case.name .. " did not fall back to oxfmt")
  expect(opts.format_on_save(bufnr).lsp_format == "never", "ESLint/no-config allowed LSP formatting")
end

local fallback = opts.formatters.oxfmt_fallback
expect(fallback.inherit == "oxfmt", "oxfmt_fallback does not inherit conform's oxfmt")
expect(
  fallback.prepend_args[1] == "--config"
    and fallback.prepend_args[2] == vim.fs.joinpath(vim.env.HOME, ".oxfmtrc.json"),
  "oxfmt_fallback does not pin ~/.oxfmtrc.json"
)

local outer = vim.fs.joinpath(temp, "boundary")
vim.fn.mkdir(vim.fs.joinpath(outer, ".git"), "p")
write(vim.fs.joinpath(outer, ".prettierrc"), "{}")
local inner = vim.fs.joinpath(outer, "inner")
vim.fn.mkdir(vim.fs.joinpath(inner, ".git"), "p")
local bounded = fixture("placeholder", {}, "file.ts", "typescript")
vim.api.nvim_buf_set_name(bounded, vim.fs.joinpath(inner, "file.ts"))
expect(names(bounded, "typescript") == "oxfmt_fallback", "formatter lookup crossed a VCS boundary")

for _, name in ipairs({
  "prettier.config.ts",
  "prettier.config.mts",
  "prettier.config.cts",
  ".prettierrc.ts",
  ".prettierrc.mts",
  ".prettierrc.cts",
}) do
  local bufnr = fixture("modern-" .. name, { [name] = "export default {}" }, "src/file.ts", "typescript")
  expect(names(bufnr, "typescript") == "prettierd,prettier", name .. " was not recognized")
end

-- A "prettier" key in package.json is a config only when it holds settings.
for _, case in ipairs({
  { name = "object", json = '{"prettier":{}}', want = "prettierd,prettier" },
  { name = "shared", json = '{"prettier":"@example/prettier-config"}', want = "prettierd,prettier" },
  { name = "script", json = '{"scripts":{"prettier":"prettier ."}}', want = "oxfmt_fallback" },
  { name = "null", json = '{"prettier":null}', want = "oxfmt_fallback" },
  { name = "invalid", json = '{"prettier":', want = "oxfmt_fallback" },
}) do
  local bufnr = fixture("package-" .. case.name, { ["package.json"] = case.json }, "src/file.ts", "typescript")
  expect(names(bufnr, "typescript") == case.want, case.name .. " package.json")
end

local c = fixture("c", {}, "main.c", "c")
expect(opts.format_on_save(c).lsp_format == "never", "C enabled LSP fallback")

local manual
package.loaded.conform = {
  format = function(options)
    manual = options
  end,
}
vim.api.nvim_set_current_buf(unsupported)
local keys = {}
for _, key in ipairs(spec.keys) do
  keys[key[1]] = key[2]
end
keys["<leader>cf"]()
expect(manual.async and manual.lsp_format == "never", "<leader>cf bypassed formatter ownership")

keys["<leader>uf"]()
expect(opts.format_on_save(unsupported) == nil, "<leader>uf left format on save enabled")
expect(opts.format_on_save(mixed) ~= nil, "<leader>uf reached another buffer")
manual = nil
keys["<leader>cf"]()
expect(manual ~= nil, "<leader>uf disabled manual formatting")
keys["<leader>uf"]()
expect(opts.format_on_save(unsupported) ~= nil, "<leader>uf did not enable format on save again")

cleanup()
print("formatting checks passed")
