local M = {}

function M.goto_source_definition(client, bufnr)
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
  end, bufnr)
end

return M
