-- Hyprland Lua config entrypoint.

require("conf.monitors")
require("conf.configuration")
require("conf.animations")
require("conf.autostart")
require("conf.keybinds")
require("conf.windowrules")
require("conf.toggles").apply()
require("host")
