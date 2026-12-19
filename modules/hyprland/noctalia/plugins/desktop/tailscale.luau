local status = require("./status.luau")
noctalia.setUpdateInterval(30000)
barWidget.setGlyph("network")

update = status({ "desktop-tailscale", "status" }, function(state)
	barWidget.setGlyphColor(if state == "connected" then "primary" else "outline")
end)
onIpc = update
