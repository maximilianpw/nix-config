-- What differs from rex-blood's defaults on the Linux desktop (~/.config/rex-blood/init.lua).
-- Custom actions and shared bindings stay in ~/.config/rex/init.lua: the Rex server runs those.

-- kim_session finds the host by this label.
rex.host({ label = "kim", endpoint = "http://kim.liger-shilling.ts.net:7297" })

-- The keys of ~/.config/rex/init.lua, with Alt for Cmd and Ctrl+Alt for Option+Cmd, because Super is Hyprland's.
for key, action in pairs({
  ["alt+b"] = "move_pane_to_new_tab",
  ["alt+e"] = "run_split",
  ["alt+g"] = "lazygit_float",
  ["alt+i"] = "kim_session",
  ["alt+j"] = "workspace_open",
  ["alt+o"] = "project_open",
  ["alt+u"] = "agents_fanout",
  ["ctrl+alt+d"] = "lazydocker_float",
  ["ctrl+alt+shift+enter"] = "minimize_floating_panes",
}) do
  rex.bind(key, action)
end
rex.bind("ctrl+alt+r", "client.mode.enter", { name = "resize" })

rex.bind("alt+p", "client.palette.toggle")

-- While Find is open, Alt+G goes through what was found instead of opening Lazygit.
rex.bind("alt+g", "client.find.next", {}, { when = "searching" })
