-- Plugin spec registry for lz.n. Nix supplies every plugin (see
-- users/maxpw/neovim/plugins.nix); every file under lua/plugins/ is a spec that
-- decides what loads, when.
local M = {}

local plugins_dir = vim.fs.joinpath(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))), "plugins")

M.modules = vim.tbl_map(function(path)
  return "plugins." .. path:sub(#plugins_dir + 2, -5):gsub("/", ".")
end, vim.fn.globpath(plugins_dir, "**/*.lua", true, true))
table.sort(M.modules)

function M.specs()
  return vim.tbl_map(require, M.modules)
end

-- Add plugins that have no spec of their own (libraries and extensions that
-- other plugins need). Nix keeps them in pack/*/opt.
function M.packadd(...)
  for _, name in ipairs({ ... }) do
    vim.cmd.packadd(name)
  end
end

-- Load plugins that do have specs, running their before/after hooks.
function M.trigger(...)
  require("lz.n").trigger_load({ ... })
end

function M.setup()
  require("lz.n").load(M.specs())
end

return M
