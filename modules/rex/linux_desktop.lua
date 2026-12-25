-- kim_session finds the host by this label.
rex.host({ label = "kim", endpoint = "http://kim.liger-shilling.ts.net:7297" })

-- Super is Hyprland's, so Cmd becomes Alt and Option+Cmd becomes Ctrl+Alt.
for _, binding in ipairs(rex.bindings()) do
  if binding.key:find("cmd+", 1, true) then
    local stand_in = binding.key:find("alt+", 1, true) and "ctrl+" or "alt+"
    local key = binding.key:gsub("cmd%+", stand_in)
    rex.bind((binding.mode and binding.mode .. "/" or "") .. key, binding.action or binding.fn, binding.args)
  end
end

rex.bind("alt+p", "client.palette.toggle")

-- While Find is open, Alt+G goes through what was found instead of opening Lazygit.
rex.bind("alt+g", "client.find.next", { when = "searching" })
