-- `blood lint` for nvim-lint, which loads lint.linters.<name> on first use.
-- Type and ownership errors come from `blood lsp`. While a package has any,
-- `blood lint` reports those instead of findings, so they are ignored here.
local severities = {
  warning = vim.diagnostic.severity.WARN,
  advice = vim.diagnostic.severity.HINT,
}

-- Findings about a whole definition carry its name but no span.
local function definition_range(bufnr, def_name)
  local name = def_name:match("[^.]+$")
  local ok, parser = pcall(vim.treesitter.get_parser, bufnr, "blood")
  if ok and parser then
    local root = parser:parse()[1]:root()
    local query = vim.treesitter.query.parse("blood", "(source_file (_ name: (_) @name))")
    for _, node in query:iter_captures(root, bufnr) do
      if vim.treesitter.get_node_text(node, bufnr) == name then
        return node:range()
      end
    end
  end
  return 0, 0, 0, 0
end

local linter = {
  cmd = "blood",
  args = { "lint", "--json" },
  stdin = false,
  stream = "stdout",
  ignore_exitcode = true,
  parser = function(output, bufnr)
    local ok, report = pcall(vim.json.decode, output, { luanil = { object = true } })
    if not ok or type(report) ~= "table" then
      return {}
    end
    return vim.tbl_map(function(finding)
      local lnum, col, end_lnum, end_col
      local span = finding.span
      if span then
        lnum, col = span.line - 1, span.col - 1
        -- Spans can cover several lines; underline only the first.
        end_lnum, end_col = lnum, col + #span.snippet:match("^[^\n]*")
      else
        lnum, col, end_lnum, end_col = definition_range(bufnr, finding.def_name)
      end
      return {
        lnum = lnum,
        col = col,
        end_lnum = end_lnum,
        end_col = end_col,
        severity = severities[finding.severity] or vim.diagnostic.severity.WARN,
        source = "blood lint",
        code = finding.rule,
        message = finding.message .. (finding.suggestion and "\nfix: " .. finding.suggestion or ""),
      }
    end, report.findings or {})
  end,
}

-- `blood` writes its .blood store into the directory it runs from, so run at
-- the root `blood lsp` uses rather than wherever Neovim was started.
return function()
  local root = vim.fs.root(0, "workspace.blood") or vim.fs.root(0, "package.blood")
  return vim.tbl_extend("force", linter, { cwd = root or vim.fn.expand("%:p:h") })
end
