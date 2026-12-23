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

print("Blood editing passed")
