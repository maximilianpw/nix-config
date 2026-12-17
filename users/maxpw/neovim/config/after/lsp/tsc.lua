-- typescript-go registers a watcher glob "bundled:///libs/**/*" for the lib.d.ts
-- files embedded in its binary. vim.glob rejects the URI scheme and Neovim
-- reports "file watcher failed: Invalid glob". Nothing on disk backs it, so drop
-- watchers whose glob or base is a non-file: URI.
local function on_disk(watcher)
  local pattern = watcher.globPattern
  local target = pattern
  if type(pattern) ~= "string" then
    target = type(pattern.baseUri) == "string" and pattern.baseUri or pattern.baseUri.uri
  end
  local scheme = target:match("^(%a[%w+.-]*):")
  return scheme == nil or scheme == "file"
end

return {
  handlers = {
    ["client/registerCapability"] = function(err, params, ctx)
      for _, reg in ipairs(params.registrations) do
        local options = reg.registerOptions
        if reg.method == "workspace/didChangeWatchedFiles" and options and options.watchers then
          options.watchers = vim.tbl_filter(on_disk, options.watchers)
        end
      end
      return vim.lsp.handlers["client/registerCapability"](err, params, ctx)
    end,
  },
}
