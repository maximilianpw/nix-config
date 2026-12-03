-- Package integrity for the terminal editor: no legacy runtime paths, every
-- registered plugin is packaged once, every plugin hook runs, native libraries
-- and Treesitter grammars come from Nix, and nothing is installed at runtime.
local registry = require("config.plugins")

local errors = {}
local notify = vim.notify
vim.notify = function(msg, level, ...)
  if level and level >= vim.log.levels.ERROR then
    errors[#errors + 1] = msg
  end
  return notify(msg, level, ...)
end

assert(vim.fs.basename(vim.fn.stdpath("data")) == "nvim", "editor state is not under the default nvim app name")

-- Only store paths (plus nvim-treesitter's manual-install escape hatch) may be on the runtimepath.
for _, dir in ipairs(vim.api.nvim_list_runtime_paths()) do
  local allowed = vim.startswith(dir, "/nix/store/") or dir:find("treesitter-manual-installs", 1, true)
  assert(allowed, "impure runtimepath entry: " .. dir)
end
assert(#vim.api.nvim_get_runtime_file("plugin/legacy.lua", true) == 0, "legacy plugin directory is on the runtimepath")
for _, file in ipairs(vim.api.nvim_get_runtime_file("lsp/lua_ls.lua", true)) do
  assert(vim.startswith(file, "/nix/store/"), "legacy lsp/ config discovered: " .. file)
end

-- Every registered spec resolves to exactly one packaged plugin.
local names = {}
for _, spec in ipairs(registry.specs()) do
  local list = type(spec[1]) == "table" and spec or { spec }
  for _, s in ipairs(list) do
    local dirs = vim.fn.globpath(vim.o.packpath, "pack/*/*/" .. s[1], false, true)
    assert(#dirs == 1, s[1] .. " is packaged " .. #dirs .. " times")
    names[#names + 1] = s[1]
  end
end

-- Run every after-hook.
require("lz.n").trigger_load(names)
vim.wait(200)
assert(#errors == 0, "plugin hooks reported errors:\n" .. table.concat(errors, "\n"))

-- Native components must be the Nix-built ones.
local fuzzy = require("blink.cmp.fuzzy")
assert(
  fuzzy.implementation_type == "rust",
  "blink.cmp is not using its Rust matcher: " .. tostring(fuzzy.implementation_type)
)
local ok_fff, fff_rust = pcall(require, "fff.rust")
assert(ok_fff and type(fff_rust) == "table", "fff.nvim native library failed to load: " .. tostring(fff_rust))
-- Without the Nix-built library codediff would try to download one on first use.
assert(require("codediff.core.installer.libvscode_diff").is_installed(), "codediff.nvim native library is missing")
-- nixpkgs links its own codediff-watcher build into the plugin; anything else
-- means codediff fell back to downloading one or to polling.
local watcher_binary, watcher_error = false, nil
require("codediff.core.installer.watcher").ensure(function(binary, err)
  watcher_binary, watcher_error = binary, err
end)
assert(
  type(watcher_binary) == "string"
    and vim.uv.fs_realpath(watcher_binary):match("^/nix/store/[^/]+%-codediff%-watcher%-")
    and vim.fn.executable(watcher_binary) == 1,
  "codediff.nvim is not using the Nix-built watcher: " .. tostring(watcher_binary) .. " " .. tostring(watcher_error)
)

vim.wait(1000, function()
  return vim.o.clipboard == "unnamedplus"
end)
assert(vim.o.clipboard == "unnamedplus", "system clipboard is not synced")
-- On Linux the check sandbox has no display, like a Rex or SSH session.
if vim.fn.has("linux") == 1 then
  assert(vim.g.clipboard and vim.g.clipboard.name == "OSC 52 (copy only)", "remote sessions have no clipboard provider")
  vim.fn.setreg("+", { "copied", "lines" }, "V")
  assert(vim.deep_equal(vim.fn.getreg("+", 1, true), { "copied", "lines" }), "OSC 52 clipboard lost the last yank")
end

for _, lang in ipairs(vim.g.maxpw_treesitter_parsers) do
  assert(vim.treesitter.language.add(lang), "missing Treesitter parser: " .. lang)
  for _, parser in ipairs(vim.api.nvim_get_runtime_file("parser/" .. lang .. ".so", true)) do
    assert(vim.startswith(parser, "/nix/store/"), "non-Nix parser for " .. lang .. ": " .. parser)
  end
end
for _, lang in ipairs({ "javascript", "tsx", "typescript", "lua", "markdown" }) do
  assert(vim.treesitter.query.get(lang, "highlights"), "missing highlight queries: " .. lang)
end

-- Nothing may have been fetched or compiled into writable locations.
for _, path in ipairs({
  vim.fs.joinpath(vim.fn.stdpath("data"), "lazy"),
  vim.fs.joinpath(vim.fn.stdpath("data"), "site", "parser"),
  vim.fs.joinpath(vim.fn.stdpath("cache"), "treesitter-manual-installs", "parser"),
}) do
  assert(not vim.uv.fs_stat(path), "runtime install detected: " .. path)
end

print("terminal package integrity passed (" .. #names .. " plugins)")
