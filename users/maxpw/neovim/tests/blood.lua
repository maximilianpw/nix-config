-- Blood's grammar and queries are packaged here rather than by nvim-treesitter,
-- so check that highlighting, folds, textobjects and typed indentation all work.
local function edit(lines)
  vim.cmd("enew!")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.cmd.file(vim.fn.tempname() .. ".blood")
  vim.cmd("filetype detect")
end

require("config.plugins").trigger("nvim-treesitter")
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

print("Blood editing passed")
