-- Startup Applications
-- ====================

local hypr = require("lib")

hl.on("hyprland.start", function()
	-- Home Manager owns the bar, wallpaper and other session services.
	hypr.exec_once({
		"1password --silent",
		"blueman-applet",
		"librepods --hide",
	})
end)
