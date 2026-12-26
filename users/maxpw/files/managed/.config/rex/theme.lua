-- The app keeps themes in a settings blob keyed by a generated ID, so they can
-- only be imported (modules/terminal/rex/darwin.nix). The app reads this path on its own
-- machine: run the action from a session on Joyce's server.
rex.action({
  name = "import_catppuccin_mocha",
  title = "Import Catppuccin Mocha Theme",
  category = "Appearance",
  keywords = "theme catppuccin mocha",
  run = function()
    rex.client.queue("client.theme.import", {
      path = os.getenv("HOME") .. "/.config/rex/themes/catppuccin-mocha",
    })
  end,
})
