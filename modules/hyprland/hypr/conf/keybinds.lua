-- Key Bindings
-- ============
-- Every bind carries a description; SUPER + / lists them all.

local hypr = require("lib")
local toggles = require("conf.toggles")
local mod = hypr.mod
local hyper = hypr.hyper
local dsp = hl.dsp
local shell = require("host")
local quickshell = shell == "quickshell"
local desktop = "qs ipc -c desktop call bar "

-- Rune manages tabs and panes, but native windows belong to Hyprland.
local function in_rune(action)
	return function()
		local window = hl.get_active_window()
		if window and window.class == "dev.shuv.rex-rune" then
			return hl.dispatch(action)
		end
		return { pass_event = true }
	end
end

hypr.combo_binds("ALT + SHIFT", {
	{ "N", in_rune(dsp.exec_cmd("rex-rune")), "New Rune window" },
	{ "W", in_rune(dsp.window.close()), "Close Rune window" },
})

-- Window management
hypr.combo_binds(mod, {
	{ "Return", dsp.exec_cmd("ghostty"), "Terminal" },
	{ "Q", dsp.window.close(), "Close window" },
	{ "F", dsp.window.fullscreen({ action = "toggle" }), "Toggle fullscreen" },
	{ "D", dsp.window.float({ action = "toggle" }), "Toggle floating" },
	{ "S", dsp.layout("togglesplit"), "Toggle split direction" },
	{ "SHIFT + S", dsp.window.pseudo(), "Toggle pseudotile" },
})

-- Navigation and window movement
for _, direction in ipairs({
	{ key = "H", value = "l", name = "left" },
	{ key = "J", value = "d", name = "down" },
	{ key = "K", value = "u", name = "up" },
	{ key = "L", value = "r", name = "right" },
}) do
	hypr.bind_combo(mod, direction.key, dsp.focus({ direction = direction.value }), "Focus " .. direction.name)
	hypr.bind_combo(
		mod .. " + CTRL",
		direction.key,
		dsp.window.move({ direction = direction.value }),
		"Move window " .. direction.name
	)
end

-- Master flow (WS 3)
hypr.combo_binds(mod, {
	{ "SHIFT + Return", dsp.layout("swapwithmaster"), "Swap with master" },
	{ "Semicolon", dsp.layout("cyclenext"), "Next window in layout" },
	{ "Apostrophe", dsp.layout("cycleprev"), "Previous window in layout" },
})

-- Master orientation + size on-the-fly
hypr.combo_binds(mod, {
	{ "G", dsp.layout("orientationnext"), "Next master orientation" },
	{ "Equal", dsp.layout("mfact +0.05"), "Grow master" },
	{ "Minus", dsp.layout("mfact -0.05"), "Shrink master" },
})

hypr.bind_combo(mod, "ALT + SPACE", toggles.cycle_layout, "Cycle workspace layout (dwindle, scrolling, master)")

-- Workspace navigation
hypr.combo_binds(mod, {
	{ "BACKSPACE", dsp.focus({ workspace = "previous" }), "Previous workspace" },
	{ "SHIFT + BACKSPACE", dsp.window.move({ workspace = "previous" }), "Move window to previous workspace" },
})

-- Next/Prev with wrap
hypr.combo_binds(mod .. " + CTRL", {
	{ "Right", dsp.focus({ workspace = "e+1" }), "Next workspace" },
	{ "Left", dsp.focus({ workspace = "e-1" }), "Previous workspace" },
})

-- Move focused window to next/prev workspace (wrap)
hypr.combo_binds(mod .. " + CTRL + SHIFT", {
	{ "Right", dsp.window.move({ workspace = "e+1" }), "Move window to next workspace" },
	{ "Left", dsp.window.move({ workspace = "e-1" }), "Move window to previous workspace" },
})

-- Tab through windows
hypr.combo_binds(mod, {
	{ "Tab", dsp.window.cycle_next({}), "Next window" },
	{ quickshell and "CTRL + Tab" or "SHIFT + Tab", dsp.window.cycle_next({ prev = true }), "Previous window" },
})

-- Grouped/tabbed windows
hypr.combo_binds(mod, {
	{ "T", dsp.group.toggle({}), "Toggle window group" },
	{ "SHIFT + T", dsp.group.lock(), "Lock window group" },
	{ "BracketLeft", dsp.group.prev({}), "Previous tab in group" },
	{ "BracketRight", dsp.group.next({}), "Next tab in group" },
})

-- Persists across reloads (conf/toggles.lua)
hypr.bind_combo(mod, "O", function()
	toggles.flip("transparent")
end, "Toggle window transparency")

-- Workspaces
for i = 1, 9 do
	hypr.bind_combo(mod, tostring(i), dsp.focus({ workspace = i }), "Workspace " .. i)
	hypr.bind_combo(
		mod .. " + SHIFT",
		tostring(i),
		dsp.window.move({ workspace = i }),
		"Move window to workspace " .. i
	)
end

-- Mouse bindings
hypr.combo_binds(mod, {
	{ "mouse:272", dsp.window.drag(), "Move window", { mouse = true } },
	{ "mouse:273", dsp.window.resize(), "Resize window", { mouse = true } },
	{ "mouse_down", dsp.focus({ workspace = "e+1" }), "Next workspace" },
	{ "mouse_up", dsp.focus({ workspace = "e-1" }), "Previous workspace" },
})

-- Applications
hypr.exec_combo_binds(mod, {
	{ "SPACE", "vicinae vicinae://toggle", "Launcher" },
	{ "E", "nautilus", "Files" },
	{ "SHIFT + E", "ghostty -e yazi", "Files (yazi)" },
	{ "Slash", quickshell and desktop .. "panel shortcuts" or "keybinds-menu", "Show keybindings" },
})

-- Hyper key = Caps Lock held (tap = Escape, via keyd).
hypr.exec_combo_binds(hyper, {
	{ "1", "focus-or-launch helium helium", "Focus or launch Helium" },
	{ "3", "focus-or-launch com.mitchellh.ghostty ghostty", "Focus or launch Ghostty" },
	{ "5", "focus-or-launch discord discord", "Focus or launch Discord" },
	{ "l", "focus-or-launch chrome-linear.app__-Default helium --app=https://linear.app", "Focus or launch Linear" },
	{ "m", "focus-or-launch ly.anoma.inbox inbox", "Focus or launch Crypt" },
	{ "o", "focus-or-launch md.obsidian.Obsidian obsidian", "Focus or launch Obsidian" },
	{ "v", [[vicinae 'vicinae://launch/clipboard/history?toggle=true']], "Clipboard history" },
	{ "p", "focus-or-launch 1password 1password", "Focus or launch 1Password" },
})

-- Send current window to special (scratchpad) and show/hide it
hypr.combo_binds(mod, {
	{ "Y", dsp.window.move({ workspace = "special", follow = false }), "Send window to scratchpad" },
	{ "SHIFT + Y", dsp.workspace.toggle_special(""), "Toggle scratchpad" },
})

-- Utilities
hypr.exec_combo_binds(mod, {
	{ "V", [[vicinae 'vicinae://launch/clipboard/history?toggle=true']], "Clipboard history" },
	{ "SHIFT + N", "desktop-toggle nightlight", "Toggle night light" },
	{ "CTRL + I", "desktop-toggle idle", "Toggle stay awake for 2 hours" },
})

if quickshell then
	hypr.exec_combo_binds(mod, {
		{ "SHIFT + Tab", desktop .. "panel overview", "Workspace overview" },
		{ "X", desktop .. "panel controls", "Control centre" },
		{ "SHIFT + ESCAPE", desktop .. "panel session", "Power menu" },
		{ "N", desktop .. "panel notifications", "Notification centre" },
		{ "Comma", desktop .. "dismiss", "Dismiss visible notifications" },
		{ "SHIFT + Comma", desktop .. "clear", "Clear notification history" },
		{ "CTRL + Comma", desktop .. "toggleDnd", "Toggle do not disturb" },
		{ "ALT + Comma", desktop .. "invoke", "Run latest notification's action" },
	})
else
	hypr.exec_combo_binds(mod, {
		{ "SHIFT + ESCAPE", "wlogout -p layer-shell", "Power menu" },
		{ "N", "swaync-client -t -sw", "Notification centre" },
		{ "Comma", "swaync-client --close-latest -sw", "Dismiss latest notification" },
		{ "SHIFT + Comma", "swaync-client -C -sw", "Dismiss all notifications" },
		{ "CTRL + Comma", "swaync-client -d -sw", "Toggle do not disturb" },
		{ "ALT + Comma", "swaync-client -a 0 -sw", "Run latest notification's action" },
	})
end

-- Screenshots
hypr.exec_combo_binds(mod, {
	{ "P", "screenshot region", "Screenshot region or window (save + copy)" },
	{ "SHIFT + P", "screenshot edit", "Screenshot region into editor" },
	{ "CTRL + P", "screenshot output", "Screenshot monitor (save + copy)" },
	{ "ALT + P", "screen-record", "Start/stop region recording" },
	{ "ALT + SHIFT + P", "screen-record mic", "Start/stop region recording with microphone" },
})
hypr.bind("Print", dsp.exec_cmd("screenshot region"), "Screenshot region or window (save + copy)")

-- Media Keys
-- ==========
-- ALT steps volume by 1% instead of 5%.
-- The hardware keys still work while the shell is restarting.
local function osd(command, args, kind)
	if not quickshell then
		return dsp.exec_cmd("swayosd-client " .. args)
	end
	return dsp.exec_cmd(command .. " && " .. desktop .. "osd " .. (kind or "volume"))
end

local repeatable = { locked = true, repeating = true }
hypr.binds({
	{
		"XF86AudioRaiseVolume",
		osd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", "--output-volume +5 --max-volume 100"),
		"Volume up",
		repeatable,
	},
	{
		"XF86AudioLowerVolume",
		osd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "--output-volume -5"),
		"Volume down",
		repeatable,
	},
	{
		"ALT + XF86AudioRaiseVolume",
		osd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+", "--output-volume +1 --max-volume 100"),
		"Volume up 1%",
		repeatable,
	},
	{
		"ALT + XF86AudioLowerVolume",
		osd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-", "--output-volume -1"),
		"Volume down 1%",
		repeatable,
	},
	{
		"XF86AudioMute",
		osd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "--output-volume mute-toggle"),
		"Mute",
		{ locked = true },
	},
	{
		"XF86AudioMicMute",
		osd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", "--input-volume mute-toggle", "microphone"),
		"Mute microphone",
		{ locked = true },
	},
	{
		"XF86MonBrightnessUp",
		osd("brightnessctl -q -c backlight set +5%", "--brightness +5", "brightness"),
		"Brightness up",
		repeatable,
	},
	{
		"XF86MonBrightnessDown",
		osd("brightnessctl -q -c backlight -n set 5%-", "--brightness -5 --min-brightness 1", "brightness"),
		"Brightness down",
		repeatable,
	},
})

-- Media playback control
hypr.binds({
	{ "XF86AudioPlay", dsp.exec_cmd("playerctl play-pause"), "Play/pause", { locked = true } },
	{ "XF86AudioPause", dsp.exec_cmd("playerctl play-pause"), "Play/pause", { locked = true } },
	{ "XF86AudioNext", dsp.exec_cmd("playerctl next"), "Next track", { locked = true } },
	{ "XF86AudioPrev", dsp.exec_cmd("playerctl previous"), "Previous track", { locked = true } },
})

-- Resize Mode
-- ===========

hypr.bind_combo(mod, "R", dsp.submap("resize"), "Resize mode")
hl.define_submap("resize", function()
	hypr.binds({
		{ "H", dsp.window.resize({ x = -20, y = 0, relative = true }), "Shrink width", { repeating = true } },
		{ "L", dsp.window.resize({ x = 20, y = 0, relative = true }), "Grow width", { repeating = true } },
		{ "K", dsp.window.resize({ x = 0, y = -20, relative = true }), "Shrink height", { repeating = true } },
		{ "J", dsp.window.resize({ x = 0, y = 20, relative = true }), "Grow height", { repeating = true } },
		{ "escape", dsp.submap("reset"), "Leave resize mode" },
		{ "q", dsp.submap("reset"), "Leave resize mode" },
		{ hypr.combo(mod, "R"), dsp.submap("reset"), "Leave resize mode" },
		{ "Return", dsp.submap("reset"), "Leave resize mode" },
	})
end)
