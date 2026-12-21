-- Window Rules (Lua syntax)
-- =========================

local hypr = require("lib")

-- Suppress maximize requests from all apps
hypr.window_rules({
	{
		name = "suppress-maximize-events",
		match = { class = ".*" },
		suppress_event = "maximize",
	},

	-- Fix XWayland drag issues
	{
		name = "fix-xwayland-drags",
		match = {
			class = "^$",
			title = "^$",
			xwayland = true,
			float = true,
			fullscreen = false,
			pin = false,
		},
		no_focus = true,
	},
})

-- Float common dialogs/utilities
hypr.window_rules({
	{ match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol)$" }, float = true, center = true },
	{ match = { class = "^(nm-connection-editor)$" }, float = true, center = true },
	{ match = { class = "^(\\.?blueman-manager(-wrapped)?|Blueman-manager)$" }, float = true, center = true },
	{ match = { title = "^(File Operation Progress)$" }, float = true, center = true },
	{ match = { title = "^(Open File|Save File|Authentication Required)$" }, float = true, center = true },
	{ match = { class = "^polkit-gnome-authentication-agent-1$" }, float = true, center = true },
})

-- Size rules
hypr.window_rules({
	-- tui-popup windows (bluetui, wifitui, wiremix)
	{ match = { class = "^(com\\.maxpw\\.tui\\..+)$" }, float = true, center = true, size = "1000 640" },
})

-- Picture-in-picture: small, pinned to every workspace, top-right corner
hypr.window_rules({
	{
		match = { title = "^(Picture.?in.?[Pp]icture)$" },
		float = true,
		pin = true,
		size = "600 338",
		keep_aspect_ratio = true,
		border_size = 0,
		move = "(monitor_w-window_w-40) (monitor_h*0.04)",
	},
})

-- Chromium's "is sharing your screen" bar would otherwise tile as a window
hypr.window_rules({
	{ match = { title = "^(.* is sharing (your screen|a window)\\.)$" }, workspace = "special:sharing silent" },
})

-- Players inhibit idle during playback. A paused player or fullscreen editor
-- should still lock; use the timed stay-awake toggle for presentations.
hypr.window_rules({
	{ match = { content = "game" }, idle_inhibit = "fullscreen" },
})

-- Nautilus properties dialog
hypr.window_rules({
	{
		match = {
			class = "^(org\\.gnome\\.Nautilus)$",
			title = "^(.*Properties.*)$",
		},
		float = true,
		center = true,
	},
})

-- Layer rules
hypr.layer_rules({
	{
		match = { namespace = "desktop-(panel|toast|osd|bar|capture)" },
		blur = true,
		ignore_alpha = 0.1,
		no_anim = true,
	},
	{ match = { namespace = "waybar" }, blur = true, ignore_alpha = 0.2 },
	{ match = { namespace = "waybar" }, no_anim = true },
	{ match = { namespace = "vicinae" }, blur = true, ignore_alpha = 0, no_anim = true },
	{ match = { namespace = "swaync.*" }, blur = true, ignore_alpha = 0.1 },
	{ match = { namespace = "wlogout" }, blur = true, dim_around = true },
})

-- Workspace assignments
hypr.window_rules({
	{ match = { class = "^(com\\.mitchellh\\.ghostty)$" }, workspace = "1" },
	{ match = { class = "^(helium|helium-browser|net\\.imput\\.helium)$" }, workspace = "2" },
})

-- Code (1, 3) on the desk monitor, everything else on the laptop panel.
-- Hyprland falls back to an available monitor when the desk one is unplugged.
local monitors = require("conf.monitors")

hypr.workspace_rules({
	{ workspace = "1", default_name = "term", persistent = true, monitor = monitors.desk, default = true },
	{ workspace = "2", default_name = "web", persistent = true, monitor = monitors.internal, default = true },
	{ workspace = "3", persistent = true, layout = "master", monitor = monitors.desk },
	{ workspace = "4", persistent = true, monitor = monitors.internal },
	{ workspace = "5", persistent = true, monitor = monitors.internal },
	{ workspace = "6", monitor = monitors.internal },
	{ workspace = "7", monitor = monitors.internal },
	{ workspace = "8", monitor = monitors.internal },
	{ workspace = "9", monitor = monitors.internal },
	-- Keep the normal outer gap for single-window workspaces so there is
	-- visible separation between tiled windows and the top Waybar layer.
	{ workspace = "f[1]s[false]", gaps_out = 0, gaps_in = 0 },
})

-- Smart gaps: remove borders when a workspace only has one tiled window,
-- while preserving the global decoration rounding.
hypr.window_rules({
	{ match = { float = false, workspace = "w[tv1]s[false]" }, border_size = 0 },
	{ match = { float = false, workspace = "f[1]s[false]" }, border_size = 0 },
})
