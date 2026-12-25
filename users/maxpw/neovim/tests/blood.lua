-- Blood's grammar and queries are packaged here rather than by nvim-treesitter,
-- so check that highlighting, folds, textobjects, typed indentation and lint findings all work.
local function edit(lines)
  vim.cmd("enew!")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.cmd.file(vim.fn.tempname() .. ".blood")
  vim.cmd("filetype detect")
end

require("config.plugins").trigger("nvim-treesitter")
require("config.plugins").trigger("nvim-lint")
for _, query in ipairs({ "highlights", "indents", "folds", "textobjects" }) do
  assert(vim.treesitter.query.get("blood", query), "missing Blood query: " .. query)
end

local source = {
  "namespace demo",
  "",
  '@std.Json(rename_all: "kebab-case")',
  "pub struct Point {",
  "    pub x: u32,",
  "}",
  "",
  "pub fn pick(p: Point) -> u32",
  "    needs { Exec } {",
  "    match p.x {",
  "        0 => 1,",
  "        _ => p.x,",
  "    }",
  "}",
}
edit(source)
assert(vim.bo.filetype == "blood", "filetype is " .. vim.bo.filetype)
assert(vim.bo.commentstring == "// %s", "no Blood commentstring")
assert(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()], "Blood highlighting is inactive")
assert(not vim.treesitter.get_parser(0, "blood"):parse(true)[1]:root():has_error(), "sample does not parse")
assert(vim.treesitter.foldexpr(8) == ">1", "functions do not fold")

-- Reindenting well-formed code must leave it alone.
vim.cmd("silent normal! gg=G")
local reindented = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(vim.deep_equal(reindented, source), "reindent changed the sample:\n" .. table.concat(reindented, "\n"))

-- A new line inside a block, then one after it closes.
vim.api.nvim_win_set_cursor(0, { 10, 0 })
vim.cmd("normal! o1 => 2,")
assert(vim.api.nvim_get_current_line() == "        1 => 2,", "wrong indent inside match")

-- A finding with a span keeps it; one about a whole definition lands on its name.
edit(source)
local parse = require("lint").linters.blood().parser
local findings = parse(
  vim.json.encode({
    findings = {
      {
        rule = "silent_catch",
        severity = "warning",
        def_name = "demo.pick",
        span = { line = 10, col = 5, snippet = "match p.x {\n        0 => 1," },
        message = "spanned",
        suggestion = "do this",
      },
      { rule = "unmarked_copy", severity = "advice", def_name = "demo.Point", message = "whole" },
    },
  }),
  0
)
local spanned, whole = findings[1], findings[2]
assert(spanned.lnum == 9 and spanned.col == 4 and spanned.end_col == 15, "wrong lint span: " .. vim.inspect(spanned))
assert(spanned.severity == vim.diagnostic.severity.WARN and spanned.message == "spanned\nfix: do this")
assert(whole.lnum == 3 and whole.col == 11, "finding is not on its definition: " .. vim.inspect(whole))
assert(whole.severity == vim.diagnostic.severity.HINT, "advice is not a hint")
-- A package that fails to typecheck has no findings.
assert(#parse('{"ok":false}', 0) == 0, "typecheck failure produced lint findings")

-- blood creates its store where it runs, so that must be the workspace root.
local workspace = vim.fn.tempname()
vim.fn.mkdir(workspace .. "/cli/src", "p")
vim.fn.writefile({}, workspace .. "/workspace.blood")
vim.fn.writefile({}, workspace .. "/cli/package.blood")
vim.cmd("edit! " .. workspace .. "/cli/src/main.blood")
local cwd = require("lint").linters.blood().cwd
assert(vim.uv.fs_realpath(cwd) == vim.uv.fs_realpath(workspace), "blood lint runs in " .. cwd)

-- K and gd on a type: the server finds it by its full name, `blood show` prints it.
local bin = vim.fn.tempname()
vim.fn.mkdir(bin, "p")
vim.fn.writefile({
  "#!" .. vim.fn.exepath("bash"),
  [[printf '{"ok":true,"text":"declaration of %s"}' "$3"]],
}, bin .. "/blood")
vim.fn.setfperm(bin .. "/blood", "rwxr-xr-x")
vim.env.PATH = bin .. ":" .. vim.env.PATH

local types = workspace .. "/cli/src/types.blood"
vim.fn.writefile({ "namespace demo", "", "pub struct Point {}", "pub struct Vec {}" }, types)
local declared = { ["demo.Point"] = 2, ["std.Vec"] = 3 }
vim.lsp.start({
  name = "blood",
  root_dir = workspace,
  cmd = function()
    return {
      request = function(method, params, callback)
        local result = {}
        if method == "initialize" then
          result = { capabilities = { workspaceSymbolProvider = true } }
        elseif method == "workspace/symbol" and declared[params.query] then
          local at = { line = declared[params.query], character = 11 }
          local location = { uri = vim.uri_from_fname(types), range = { start = at, ["end"] = at } }
          -- The search is fuzzy, so another name can come first.
          result = { { name = params.query .. "s" }, { name = params.query, kind = 23, location = location } }
        end
        callback(nil, result)
        return true, 1
      end,
      notify = function() end,
      is_closing = function() end,
      terminate = function() end,
    }
  end,
})
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "namespace demo", "fn f(a: Vec<demo.Point>, b: Point) { .Point }" })
vim.bo.modified = false
local using = vim.api.nvim_get_current_buf()
local fallbacks = 0
local function fall_back()
  fallbacks = fallbacks + 1
end
vim.lsp.buf.hover = fall_back
for _, case in ipairs({ { 8, "std.Vec" }, { 17, "demo.Point" }, { 28, "demo.Point" } }) do
  local col, name = unpack(case)
  vim.api.nvim_win_set_cursor(0, { 2, col })
  require("util.lsp").hover()
  local float
  vim.wait(5000, function()
    float = vim.b[using].lsp_floating_preview
    return float ~= nil
  end, 20)
  local shown = float and vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(float), 0, -1, false) or {}
  assert(vim.tbl_contains(shown, "declaration of " .. name), "K at " .. col .. " showed " .. vim.inspect(shown))
  vim.api.nvim_win_close(float, true)
  vim.b[using].lsp_floating_preview = nil

  require("util.lsp").goto_definition()
  vim.wait(5000, function()
    return vim.api.nvim_get_current_buf() ~= using
  end, 20)
  local line = vim.api.nvim_win_get_cursor(0)[1]
  assert(vim.api.nvim_get_current_buf() ~= using and line == declared[name] + 1, "gd at " .. col .. " missed " .. name)
  vim.api.nvim_set_current_buf(using)
end
-- Functions and cases without their enum are left to the server.
for _, col in ipairs({ 3, 38 }) do
  vim.api.nvim_win_set_cursor(0, { 2, col })
  require("util.lsp").hover()
  require("util.blood").goto_definition(fall_back)
end
assert(fallbacks == 4, "the server was asked " .. fallbacks .. " times instead of 4")

print("Blood editing passed")
