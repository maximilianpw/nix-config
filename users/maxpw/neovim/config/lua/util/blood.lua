-- `blood lsp` (0.0.19) hovers a type with its name alone, and has no definition
-- for one that is only named, as in a signature or a field. It does find a
-- declaration by its full name, and `blood show` prints it whole.
local locals = require("util.blood_locals")

local M = {}

-- What the name under the cursor can stand for, up to the part the cursor is
-- on. Names without dots belong to the file's namespace or to the prelude.
local function candidates()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local name
  for start, path, stop in line:gmatch("()([%a_][%w_.]*)()") do
    if start <= col + 1 and col + 1 < stop then
      -- `.Leaf` is a case of an enum that the text does not name.
      if line:sub(start - 1, start - 1) == "." then
        return {}
      end
      local dot = path:find(".", col + 2 - start, true)
      name = dot and path:sub(1, dot - 1) or path
      break
    end
  end
  -- The server answers well for functions, which are lowercase.
  if not name or not name:match("[^.]+$"):match("^%u") then
    return {}
  end

  local names = { "std." .. name }
  if name:find(".", 1, true) then
    table.insert(names, 1, name)
  end
  -- A file can have several namespaces, each up to the next.
  for lnum = row, 1, -1 do
    local namespace = vim.fn.getline(lnum):match("^namespace%s+([%w_.]+)")
    if namespace then
      table.insert(names, 1, namespace .. "." .. name)
      break
    end
  end
  return names
end

-- The server can take seconds after it opened another package, and an answer is
-- no use any more once the cursor has moved on.
local function unless_moved(callback)
  local buffer, cursor = vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)
  return function(...)
    if vim.api.nvim_get_current_buf() == buffer and vim.deep_equal(vim.api.nvim_win_get_cursor(0), cursor) then
      return callback(...)
    end
  end
end

local function find_type(on_found, otherwise)
  local client = vim.lsp.get_clients({ bufnr = 0, name = "blood" })[1]
  local names = client and candidates() or {}
  local function try(i)
    if not names[i] then
      return otherwise()
    end
    local on_symbols = unless_moved(function(_, symbols)
      for _, symbol in ipairs(symbols or {}) do
        if symbol.name == names[i] then
          return on_found(client, symbol)
        end
      end
      try(i + 1)
    end)
    client:request("workspace/symbol", { query = names[i] }, on_symbols, 0)
  end
  try(1)
end

local function show_code(code)
  local lines = vim.split("```blood\n" .. code .. "\n```", "\n")
  vim.lsp.util.open_floating_preview(lines, "markdown", { focus_id = "blood" })
end

-- The signature of the function named at `position`.
local function with_signature(position, on_signature)
  local client = vim.lsp.get_clients({ bufnr = 0, name = "blood" })[1]
  if not position or not client then
    return on_signature(nil)
  end
  local row, col = unpack(position)
  local line = vim.fn.getline(row + 1)
  local name = line:match("^[%w_]+", col + 1)
  local params = {
    textDocument = vim.lsp.util.make_text_document_params(0),
    position = { line = row, character = vim.str_utfindex(line, client.offset_encoding, col) },
  }
  local on_hover = unless_moved(function(_, hover)
    local shown = vim.tbl_get(hover or {}, "contents", "value") or ""
    local signature = shown:match("^```blood\n(.-)\n```")
    -- For what it doesn't know, the server can show what is around it.
    local is_its_own = signature and signature:find("fn [%w_.]*%f[%w_]" .. name .. "%f[^%w_]")
    on_signature(is_its_own and signature or nil)
  end)
  client:request("textDocument/hover", params, on_hover, 0)
end

function M.goto_definition(otherwise)
  local position = locals.position()
  if position then
    vim.cmd("normal! m'")
    vim.api.nvim_win_set_cursor(0, { position[1] + 1, position[2] })
    return
  end
  find_type(function(client, symbol)
    vim.lsp.util.show_document(symbol.location, client.offset_encoding, { focus = true })
  end, otherwise)
end

function M.hover()
  local lines, called = locals.describe()
  if lines then
    return with_signature(called, function(signature)
      show_code(table.concat(vim.list_extend(lines, { signature }), "\n"))
    end)
  end
  find_type(function(client, symbol)
    vim.system(
      { "blood", "show", "--json", symbol.name },
      { cwd = client.root_dir, text = true },
      vim.schedule_wrap(unless_moved(function(result)
        local ok, shown = pcall(vim.json.decode, result.stdout)
        if not ok or not shown.ok then
          return vim.lsp.buf.hover()
        end
        show_code(shown.text)
      end))
    )
  end, vim.lsp.buf.hover)
end

return M
