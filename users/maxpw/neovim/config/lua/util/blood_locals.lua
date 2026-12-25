-- `blood lsp` (0.0.19) knows nothing about parameters and local variables, so
-- their declarations are found in the syntax tree.
local M = {}

local function field(node, name)
  return node:field(name)[1]
end

local function text(node)
  return vim.treesitter.get_node_text(node, 0)
end

-- Whether an identifier stands for a variable, rather than for a field, a
-- label or a part of a longer name.
local function is_variable(identifier)
  local parent = identifier:parent()
  local kind = parent and parent:type()
  if kind == "path_segment" then
    return parent:equal(parent:parent():named_child(0))
  elseif kind == "field_initializer" then
    return field(parent, "value") == nil
  end
  return kind == "parameter" or kind == "block_params"
end

local function named_in(pattern, name)
  if pattern:type() == "identifier" then
    return text(pattern) == name and is_variable(pattern) and pattern or nil
  end
  for child in pattern:iter_children() do
    local found = named_in(child, name)
    if found then
      return found
    end
  end
end

local function is_test(node)
  for child in node:iter_children() do
    if child:type() == "is" then
      return true
    end
  end
  return false
end

-- `x is .Some(y)` names `y`, also as one of several conditions.
local function named_by_condition(condition, name)
  if condition:type() ~= "binary_expr" then
    return
  end
  local left, right = field(condition, "left"), field(condition, "right")
  if is_test(condition) then
    return named_in(right, name), condition
  end
  local found, declaration = named_by_condition(right, name)
  if found then
    return found, declaration
  end
  return named_by_condition(left, name)
end

-- What `scope` itself names for its part `child`.
local function named_by(scope, child, name)
  local kind = scope:type()
  local function is_part(part)
    local node = field(scope, part)
    return node ~= nil and node:equal(child)
  end

  if kind == "block" then
    local found, declaration
    for part in scope:iter_children() do
      if part:equal(child) and part:type() ~= "block_params" then
        break
      end
      local let = part:type() == "statement" and part:named_child(0)
      if part:type() == "block_params" then
        found, declaration = named_in(part, name), part
      elseif let and let:type() == "let_statement" then
        local here = named_in(field(let, "pattern"), name)
        if here then
          found, declaration = here, let
        end
      end
    end
    return found, declaration
  elseif kind == "fn_item" or kind == "layer_item" then
    for part in scope:iter_children() do
      if part:type() == "parameters" then
        for parameter in part:iter_children() do
          local declared = parameter:type() == "parameter" and field(parameter, "name")
          if declared and text(declared) == name then
            return declared, parameter
          end
        end
      end
    end
  elseif kind == "if_expr" or kind == "while_expr" then
    if is_part("then") or is_part("body") then
      return named_by_condition(field(scope, "condition"), name)
    end
  elseif kind == "binary_expr" then
    if is_part("right") then
      return named_by_condition(is_test(scope) and scope or field(scope, "left"), name)
    end
  elseif kind == "let_statement" then
    if is_part("pattern") then
      return named_in(child, name), scope
    end
  elseif field(scope, "pattern") and not (is_part("iterable") or is_part("source")) then
    return named_in(field(scope, "pattern"), name), scope
  end
end

local function declaration_of(identifier)
  if not is_variable(identifier) then
    return
  end
  local name = text(identifier)
  local child, scope = identifier, identifier:parent()
  while scope do
    local found, declaration = named_by(scope, child, name)
    if found then
      return found, declaration
    end
    child, scope = scope, scope:parent()
  end
end

-- The name that says most about the type of an expression: the function it
-- calls, or the variable it is.
local function telling_name(node)
  while node do
    local kind = node:type()
    if kind == "identifier" then
      return node
    elseif kind == "call_expr" or kind == "call_block_expr" then
      node = field(node, "function")
    elseif kind == "member_expr" then
      node = field(node, "property")
    elseif kind == "comprehension" then
      node = field(node, "item")
    elseif kind == "binary_expr" then
      node = field(node, "left")
    elseif kind == "path" then
      node = node:named_child(node:named_child_count() - 1)
    elseif vim.list_contains({ "primary", "path_segment", "question_expr", "unary_expr", "list_expr" }, kind) then
      node = node:named_child(0)
    else
      return
    end
  end
end

local function summary(declaration)
  local kind = declaration:type()
  if kind == "parameter" then
    return text(declaration)
  end
  local shown = kind == "let_statement" and text(declaration) or vim.trim(vim.fn.getline(declaration:start() + 1))
  local first, rest = shown:match("^([^\n]*)(.*)$")
  return rest == "" and first or first .. " …"
end

local function under_cursor()
  local ok, parser = pcall(vim.treesitter.get_parser, 0, "blood")
  if not ok or not parser then
    return
  end
  parser:parse()
  local node = vim.treesitter.get_node()
  if node and node:type() == "identifier" then
    return node
  end
end

-- Row and column, from 0, where the variable under the cursor is declared.
function M.position()
  local node = under_cursor()
  local found = node and declaration_of(node)
  if found then
    local row, col = found:start()
    return { row, col }
  end
end

-- The declaration of the variable under the cursor, then those of the
-- variables its value comes from, as far as one says its type. `called` is
-- where a function is named whose signature says it instead.
function M.describe()
  local node = under_cursor()
  local lines, called = {}, nil
  while node and #lines < 4 do
    local found, declaration = declaration_of(node)
    if not found then
      if #lines > 0 then
        local row, col = node:start()
        called = { row, col }
      end
      break
    end
    table.insert(lines, summary(declaration))
    if field(declaration, "type") then
      break
    end
    local kind = declaration:type()
    local from = kind == "for_expr" and "iterable"
      or kind == "comprehension" and "source"
      or kind == "binary_expr" and "left"
      or "value"
    -- The value of a match arm is what it gives, not what it takes apart.
    if kind == "match_arm" or kind == "catch_arm" or kind == "block_params" then
      break
    end
    node = telling_name(field(declaration, from))
  end
  if #lines > 0 then
    return lines, called
  end
end

return M
