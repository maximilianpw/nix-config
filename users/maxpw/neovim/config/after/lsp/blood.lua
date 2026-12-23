-- nvim-lspconfig has no Blood config, so this is the whole one. `blood` comes from
-- the PATH, so a project's dev shell can supply its own compiler.
return {
  cmd = { "blood", "lsp" },
  filetypes = { "blood" },
  -- In priority order: a workspace root wins over the member package inside it.
  root_markers = { "workspace.blood", "package.blood" },
}
