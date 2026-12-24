-- rex-blood's look, hosts and keys on the Linux desktop (~/.config/rex-blood/init.lua).
-- Custom actions and shared bindings stay in ~/.config/rex/init.lua: the Rex server runs those.

-- kim_session finds the host by this label.
rex.host({ label = "kim", endpoint = "http://kim.liger-shilling.ts.net:7297" })

rex.set("font", { family = "Maple Mono NF", size = 14.5, weight = 500 })

rex.set("appearance", {
  mode = "system",
  light_theme = "merino-light",
  dark_theme = "catppuccin-mocha",
})

rex.set("panes", {
  density = "compact",
  fade_inactive = true,
  fade_inactive_headers = true,
})

-- Super is Hyprland's. Cmd becomes Alt, and Option+Cmd becomes Ctrl+Alt.
local function bind_all(bindings)
  for key, action in pairs(bindings) do
    rex.bind(key, action)
  end
end

-- Takes a key from everything that has it first, so that nothing else runs when the action can't.
local function replace(key, action)
  rex.unbind(key)
  rex.bind(key, action)
end

rex.unbind("ctrl+k", "session.switch")

bind_all({
  ["ctrl+alt+f"] = "client.full_screen.toggle",
  ["alt+w"] = "client.close",
  ["alt+shift+p"] = "client.palette.toggle",
  ["alt+p"] = "client.palette.toggle",
  ["alt+,"] = "client.settings",
  ["alt+n"] = "session.new",
  ["alt+k"] = "session.switch",
  ["alt+r"] = "session.refresh",
  ["alt+shift+t"] = "client.undo_close",
  ["alt+t"] = "client.tab.new",
  ["ctrl+alt+w"] = "client.tab.close",
  ["alt+shift+]"] = "client.tab.next",
  ["alt+shift+["] = "client.tab.previous",
  ["ctrl+alt+["] = "client.history.back",
  ["ctrl+alt+]"] = "client.history.forward",
})

replace("ctrl+tab", "client.tab.next")
replace("ctrl+shift+tab", "client.tab.previous")
replace("ctrl+shift+up", "client.tab.move.backward")
replace("ctrl+shift+down", "client.tab.move.forward")

for digit = 1, 9 do
  rex.bind(("alt+[Digit%d]"):format(digit), "client.tab.goto", { index = digit == 9 and -1 or digit })
end

for _, direction in ipairs({ "left", "right", "up", "down" }) do
  rex.bind("alt+shift+" .. direction, "pane.split." .. direction)
  rex.bind("ctrl+alt+shift+" .. direction, "pane.move." .. direction)
end

-- The actions of ~/.config/rex/init.lua and the resize mode.
replace("ctrl+alt+d", "lazydocker_float")
replace("ctrl+alt+shift+t", "client.pane_headers.toggle")
bind_all({
  ["alt+g"] = "lazygit_float",
  ["alt+o"] = "project_open",
  ["alt+e"] = "run_split",
  ["alt+j"] = "workspace_open",
  ["alt+u"] = "agents_fanout",
  ["alt+b"] = "move_pane_to_new_tab",
  ["alt+i"] = "kim_session",
})
rex.bind("ctrl+alt+r", "client.mode.enter", { name = "resize" })

bind_all({
  ["alt+d"] = "pane.split.right",
  ["alt+shift+d"] = "pane.split.down",
  ["alt+enter"] = "pane.split.auto",
  ["alt+]"] = "pane.focus_next",
  ["alt+["] = "pane.focus_previous",
  ["ctrl+alt+enter"] = "pane.float",
  ["ctrl+alt+m"] = "pane.minimize_layer",
  ["ctrl+alt+shift+enter"] = "minimize_floating_panes",
  ["alt+shift+enter"] = "pane.zoom",
  ["ctrl+alt+i"] = "pane.insert_path",
  ["alt+a"] = "pane.select_all",
  ["alt+c"] = "pane.copy",
  ["alt+v"] = "pane.paste",
  ["alt+shift+c"] = "pane.copy_mode",
  ["alt+up"] = "client.prompt.previous",
  ["alt+down"] = "client.prompt.next",
  ["alt+pageup"] = "client.scroll.page_up",
  ["alt+pagedown"] = "client.scroll.page_down",
  ["alt+f"] = "client.find.open",
  ["alt+shift+g"] = "pane.go_to_directory",
  ["alt+shift+="] = "client.font.increase",
  ["alt+="] = "client.font.increase",
  ["alt+-"] = "client.font.decrease",
  ["alt+[Digit0]"] = "client.font.reset",
  ["alt+/"] = "client.sidebar.toggle",
  ["alt+."] = "client.activity",
  ["ctrl+alt+t"] = "client.toolbar.toggle",
})

-- What a Mac does with Cmd in a line of the shell.
for key, sent in pairs({ ["alt+backspace"] = "ctrl+u", ["alt+left"] = "ctrl+a", ["alt+right"] = "ctrl+e" }) do
  rex.bind(key, "pane.send_key", { key = sent })
end

-- To the beginning and the end of the scrollback.
rex.bind("alt+home", "pane.scroll", { lines = -2147483647 })
rex.bind("alt+end", "pane.scroll", { lines = 2147483647 })

-- While Find is open, Alt+G goes through what was found instead of opening Lazygit.
rex.bind("alt+g", "client.find.next", {}, { when = "searching" })
rex.bind("alt+shift+g", "client.find.previous", {}, { when = "searching" })
