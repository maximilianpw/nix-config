local M = {}

-- TypeScript 7's own request finds the implementation behind a .d.ts, and the
-- ordinary definition when there is none. Looked up per key press, because
-- other servers attach to the same buffer in any order.
local function source_definition_client()
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
    local experimental = client.server_capabilities.experimental
    if type(experimental) == "table" and experimental.customSourceDefinitionProvider then
      return client
    end
  end
end

local function goto_source_definition(client)
  local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
  client:request("custom/textDocument/sourceDefinition", params, function(err, result)
    if err then
      vim.notify("Source definition: " .. err.message, vim.log.levels.ERROR)
      return
    end
    local locations = vim.islist(result) and result or { result }
    if #locations == 0 then
      vim.notify("No source definition found", vim.log.levels.INFO)
    elseif #locations == 1 then
      vim.lsp.util.show_document(locations[1], client.offset_encoding, { focus = true })
    else
      local items = vim.lsp.util.locations_to_items(locations, client.offset_encoding)
      vim.fn.setqflist({}, " ", { title = "Source definitions", items = items })
      vim.cmd("botright copen")
    end
  end, 0)
end

function M.goto_definition()
  local client = source_definition_client()
  if client then
    goto_source_definition(client)
  elseif vim.bo.filetype == "blood" then
    require("util.blood").goto_definition(require("snacks").picker.lsp_definitions)
  else
    require("snacks").picker.lsp_definitions()
  end
end

function M.hover()
  if vim.bo.filetype == "blood" then
    require("util.blood").hover()
  else
    vim.lsp.buf.hover()
  end
end

-- tsc has no declaration request; its ordinary definition is the .d.ts.
function M.goto_declaration()
  if source_definition_client() then
    require("snacks").picker.lsp_definitions()
  else
    vim.lsp.buf.declaration()
  end
end

return M
