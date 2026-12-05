-- Real-plugin contracts, run inside the terminal package by tests/run.sh with
-- disposable HOME/XDG directories.
local root = assert(vim.env.NVIM_CONFIG_TEST_ROOT)
local registry = require("config.plugins")

registry.trigger("nvim-treesitter")
vim.fn.mkdir(vim.fn.stdpath("state"), "p")
local fixture = vim.fs.joinpath(vim.fn.stdpath("state"), "textobjects.js")
vim.fn.writefile({ "function first() { return 1; }", "", "function second() { return 2; }" }, fixture)
vim.cmd.edit(vim.fn.fnameescape(fixture))
for _, key in ipairs({ "af", "if", "ac", "ic", "aa", "ia" }) do
  for _, mode in ipairs({ "x", "o" }) do
    assert(type(vim.fn.maparg(key, mode, false, true).callback) == "function", "Missing textobject: " .. key)
  end
end
for _, key in ipairs({ "]f", "]c", "]a", "]F", "]C", "]A", "[f", "[c", "[a", "[F", "[C", "[A" }) do
  assert(type(vim.fn.maparg(key, "n", false, true).callback) == "function", "Missing motion: " .. key)
end
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.fn.maparg("]f", "n", false, true).callback()
assert(vim.api.nvim_win_get_cursor(0)[1] == 3, "]f did not move to the second function")
vim.fn.maparg("[f", "n", false, true).callback()
assert(vim.api.nvim_win_get_cursor(0)[1] == 1, "[f did not move to the first function")
assert(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()], "Treesitter did not start")

-- snacks.bigfile keeps Treesitter, LSP and completion off minified files.
local minified = vim.fs.joinpath(vim.fn.stdpath("state"), "bundle.min.js")
vim.fn.writefile({ "var x=1;" .. string.rep("x=x+1;", 2000) }, minified)
vim.cmd.edit(vim.fn.fnameescape(minified))
assert(vim.bo.filetype == "bigfile", "minified file was not detected as a big file")
assert(not vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()], "Treesitter ran on a big file")

local blink = dofile(root .. "/lua/plugins/editor/blink.lua").opts
assert(blink.completion.list.selection.preselect == false, "Enter would accept an item the user did not select")
assert(vim.deep_equal(blink.keymap["<CR>"], { "accept", "fallback" }), "Enter is not explicit-selection accept")

-- Floats are framed by background colour: a space border painted in the
-- float's colour, never drawn lines.
local function border_of(win)
  local border = vim.api.nvim_win_get_config(win).border
  return type(border) == "table" and table.concat(border) or tostring(border)
end
assert(vim.o.winborder == "solid", "'winborder' is " .. vim.o.winborder)
local float_bg = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false }).bg
local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
assert(float_bg and border_hl.bg == float_bg, "FloatBorder is not painted in the float colour")
local ns = vim.api.nvim_create_namespace("borderless-test")
vim.diagnostic.set(ns, 0, { { lnum = 0, col = 0, message = "probe", severity = vim.diagnostic.severity.ERROR } })
local _, diagnostic_win = vim.diagnostic.open_float({ bufnr = 0, pos = 0 })
assert(diagnostic_win and not border_of(diagnostic_win):find("[^ ]"), "diagnostic float has a drawn border")
vim.api.nvim_win_close(diagnostic_win, true)
vim.diagnostic.reset(ns, 0)
local snacks_win = require("snacks").win({ border = true, text = "probe", show = true, enter = false })
assert(not border_of(snacks_win.win):find("[^ ]"), "Snacks float has a drawn border")
snacks_win:close()
for _, group in ipairs({ "NoiceCmdlinePopup", "NoiceConfirm" }) do
  assert(vim.api.nvim_get_hl(0, { name = group, link = false }).bg == float_bg, group .. " is not on the float surface")
end
-- Noice skips setup headless, so check the options it would receive.
local noice_views = dofile(root .. "/lua/plugins/ui/noice.lua").opts.views
for _, view in ipairs({ "cmdline_popup", "cmdline_input", "confirm", "popup" }) do
  local style = noice_views[view].border.style
  assert(style == "solid", "noice " .. view .. " border is " .. tostring(style))
end

-- nvim-lint maps over `args` as a list; any other shape fails every run silently.
registry.trigger("nvim-lint")
local oxlint = require("lint").linters.oxlint
oxlint = type(oxlint) == "function" and oxlint() or oxlint
assert(vim.islist(oxlint.args) and oxlint.args[1] == "--format", "oxlint args are not a list nvim-lint can run")

registry.trigger("neo-tree.nvim")
local ok_picker, picker = pcall(require, "window-picker")
assert(ok_picker and type(picker.pick_window) == "function", "neo-tree's open_with_window_picker has no picker")

print("plugin contracts passed")
